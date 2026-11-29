import 'package:co2/i18n/i18n.dart';

enum CloudAccess { direct, gateway }

/// 一家网盘的接入说明。direct 是官方 WebDAV，gateway 通过 AList 等 WebDAV 网关。
class CloudProvider {
  const CloudProvider({
    required this.id,
    required this.nameKey,
    required this.access,
    required this.summaryZh,
    required this.summaryEn,
    required this.stepsZh,
    required this.stepsEn,
    this.presetUrl = '',
    this.noteZh = '',
    this.noteEn = '',
  });

  final String id;
  final String nameKey;
  final CloudAccess access;
  final String summaryZh;
  final String summaryEn;
  final List<String> stepsZh;
  final List<String> stepsEn;
  final String presetUrl;
  final String noteZh;
  final String noteEn;

  String get name => t(nameKey);
  bool get isZh => I18n.current == AppLanguage.zh;
  String get summary => isZh ? summaryZh : summaryEn;
  List<String> get steps => isZh ? stepsZh : stepsEn;
  String get note => isZh ? noteZh : noteEn;
}

const List<CloudProvider> cloudProviders = [
  CloudProvider(
    id: 'jianguoyun',
    nameKey: '坚果云',
    access: CloudAccess.direct,
    presetUrl: 'https://dav.jianguoyun.com/dav/',
    summaryZh: '官方 WebDAV，个人备份最省事。',
    summaryEn: 'Official WebDAV. The simplest personal backup.',
    stepsZh: [
      '登录坚果云网页版，进入「账户信息 → 安全选项 → 第三方应用管理」。',
      '添加应用并生成应用密码，不要使用登录密码。',
      '在 CO2 里选择这个方案，服务器填 https://dav.jianguoyun.com/dav/。',
      '用户名填坚果云登录邮箱，密码填刚生成的应用密码。',
    ],
    stepsEn: [
      'Sign in to Jianguoyun on the web and open Account → Security → Third-party apps.',
      'Create an app password. Do not use your login password.',
      'Choose this option in CO2 and use https://dav.jianguoyun.com/dav/ as the server.',
      'Use your Jianguoyun email as the username and the app password as the password.',
    ],
    noteZh: '坚果云对 WebDAV 有请求频率限制，备份大量作品时请分几次进行。',
    noteEn: 'Jianguoyun rate-limits WebDAV. Back up large libraries in a few batches.',
  ),
  CloudProvider(
    id: 'nas',
    nameKey: 'NAS / 私有云',
    access: CloudAccess.direct,
    summaryZh: '群晖、威联通、Nextcloud 等标准 WebDAV。',
    summaryEn: 'Synology, QNAP, Nextcloud and other standard WebDAV servers.',
    stepsZh: [
      '在 NAS 套件中心安装 WebDAV Server（群晖）或 WebDAV（威联通）。',
      '启用 HTTPS，记下端口和访问地址，例如 https://nas.local:5006/。',
      '创建专用目录和账号，只给这个目录读写权限。',
      '在 CO2 填服务器地址、账号、密码和远端目录，建议目录用 co2。',
    ],
    stepsEn: [
      'Install WebDAV Server on the NAS (Synology) or WebDAV (QNAP).',
      'Enable HTTPS and note the port and address, e.g. https://nas.local:5006/.',
      'Create a dedicated folder and account with access only to that folder.',
      'Enter the server, account, password and remote folder in CO2. Use co2 as the folder.',
    ],
    noteZh: '自签名证书需要打开「允许自签名证书」；仅在信任的家庭/公司网络里使用。',
    noteEn: 'Turn on Allow self-signed certificate for self-signed NAS certificates. Use only on networks you trust.',
  ),
  CloudProvider(
    id: 'aliyun',
    nameKey: '阿里云盘',
    access: CloudAccess.gateway,
    summaryZh: '通过 AList 挂载阿里云盘，再暴露 WebDAV。',
    summaryEn: 'Mount Aliyun Drive in AList and expose it over WebDAV.',
    stepsZh: [
      '在一台常开的电脑或 NAS 上安装 AList，并打开它的管理页面。',
      '在 AList 的「存储」里添加「阿里云盘 Open」，按提示扫码授权。',
      '在 AList 的「WebDAV」里启用服务，记下地址、用户名和密码。',
      '回到 CO2，服务器填 AList 的 WebDAV 地址，远端目录填 co2。',
    ],
    stepsEn: [
      'Install AList on an always-on computer or NAS and open its admin page.',
      'Add Aliyun Drive Open under Storage and complete the QR sign-in.',
      'Enable WebDAV in AList and note the address, username and password.',
      'In CO2, use the AList WebDAV address as the server and co2 as the remote folder.',
    ],
    noteZh: '不建议把 AList 直接暴露到公网；优先在局域网或 VPN 内使用。',
    noteEn: 'Avoid exposing AList directly to the public internet. Prefer a LAN or VPN.',
  ),
  CloudProvider(
    id: 'quark',
    nameKey: '夸克云',
    access: CloudAccess.gateway,
    summaryZh: '通过 AList 挂载夸克网盘，再暴露 WebDAV。',
    summaryEn: 'Mount Quark Drive in AList and expose it over WebDAV.',
    stepsZh: [
      '在常开的设备上安装 AList，并打开管理页面。',
      '在 AList 添加「夸克网盘」存储，完成 Cookie 或扫码登录。',
      '启用 AList 的 WebDAV，记下地址和账号。',
      '回到 CO2，填 AList WebDAV 地址，远端目录填 co2。',
    ],
    stepsEn: [
      'Install AList on an always-on device and open its admin page.',
      'Add a Quark Drive storage and sign in via cookie or QR code.',
      'Enable AList WebDAV and note the address and account.',
      'In CO2, enter the AList WebDAV address and co2 as the remote folder.',
    ],
    noteZh: '夸克的登录凭据可能过期，失效后在 AList 重新登录即可。',
    noteEn: 'Quark credentials can expire. Sign in again in AList if uploads fail.',
  ),
  CloudProvider(
    id: '123pan',
    nameKey: '123云盘',
    access: CloudAccess.gateway,
    summaryZh: '通过 AList（或 CloudDrive2）挂载 123 云盘。',
    summaryEn: 'Mount 123 Cloud in AList (or CloudDrive2).',
    stepsZh: [
      '在常开设备上安装 AList 或 CloudDrive2。',
      '添加 123 云盘存储，按提示完成账号授权。',
      '启用 WebDAV 服务，记录 WebDAV 地址、用户名和密码。',
      '回到 CO2 填入地址，远端目录填 co2。',
    ],
    stepsEn: [
      'Install AList or CloudDrive2 on an always-on device.',
      'Add a 123 Cloud storage and authorize your account.',
      'Enable WebDAV and note its address, username and password.',
      'In CO2, enter the address and use co2 as the remote folder.',
    ],
    noteZh: '不同版本的 AList 对 123 云盘支持不同；如果列表为空，先升级 AList。',
    noteEn: '123 Cloud support varies by AList version. Update AList if listing is empty.',
  ),
  CloudProvider(
    id: 'baidu',
    nameKey: '百度云',
    access: CloudAccess.gateway,
    summaryZh: '通过 AList 挂载百度网盘，再暴露 WebDAV。',
    summaryEn: 'Mount Baidu Netdisk in AList and expose it over WebDAV.',
    stepsZh: [
      '安装并运行 AList，打开管理页面。',
      '添加「百度网盘」存储，完成 OAuth 授权。',
      '启用 WebDAV，记下地址和账号。',
      '在 CO2 填入 AList WebDAV 地址和远端目录 co2。',
    ],
    stepsEn: [
      'Install and run AList, then open its admin page.',
      'Add a Baidu Netdisk storage and complete OAuth authorization.',
      'Enable WebDAV and note the address and account.',
      'In CO2, enter the AList WebDAV address and remote folder co2.',
    ],
    noteZh: '百度网盘接口可能限速；建议只备份最终稿，不要每次改动都上传。',
    noteEn: 'Baidu Netdisk may throttle third-party access. Back up final files rather than every edit.',
  ),
  CloudProvider(
    id: 'huawei',
    nameKey: '华为云',
    access: CloudAccess.gateway,
    summaryZh: '通过 AList/CloudDrive2 的 WebDAV 网关接入华为云盘。',
    summaryEn: 'Use an AList or CloudDrive2 WebDAV gateway for Huawei Drive.',
    stepsZh: [
      '在常开设备上安装 AList 或 CloudDrive2。',
      '添加华为云盘存储并完成账号授权。',
      '启用 WebDAV，记录地址、用户名和密码。',
      '在 CO2 填入地址，远端目录填 co2。',
    ],
    stepsEn: [
      'Install AList or CloudDrive2 on an always-on device.',
      'Add Huawei Drive and complete account authorization.',
      'Enable WebDAV and note the address, username and password.',
      'In CO2, enter the address and use co2 as the remote folder.',
    ],
    noteZh: '华为云盘的第三方接口变化较频繁，优先使用仍在维护的网关版本。',
    noteEn: 'Huawei Drive third-party APIs change often. Use a maintained gateway version.',
  ),
  CloudProvider(
    id: 'onedrive',
    nameKey: 'OneDrive',
    access: CloudAccess.gateway,
    summaryZh: '通过 AList 的 OneDrive 存储获得 WebDAV。',
    summaryEn: 'Use AList’s OneDrive storage to get a WebDAV endpoint.',
    stepsZh: [
      '在常开设备上安装 AList。',
      '添加 OneDrive 存储，在 AList 里完成 Microsoft 账号授权。',
      '启用 WebDAV，记录地址与账号。',
      '在 CO2 填入 AList WebDAV 地址和远端目录 co2。',
    ],
    stepsEn: [
      'Install AList on an always-on device.',
      'Add OneDrive storage and complete Microsoft sign-in inside AList.',
      'Enable WebDAV and note the address and account.',
      'In CO2, enter the AList WebDAV address and remote folder co2.',
    ],
    noteZh: 'OneDrive 个人版和商业版的授权入口不同，按 AList 的存储类型选择。',
    noteEn: 'OneDrive personal and business use different authorization flows in AList.',
  ),
  CloudProvider(
    id: 'gdrive',
    nameKey: 'Google Drive',
    access: CloudAccess.gateway,
    summaryZh: '通过 AList 的 Google Drive 存储获得 WebDAV。',
    summaryEn: 'Use AList’s Google Drive storage to get a WebDAV endpoint.',
    stepsZh: [
      '在常开设备上安装 AList。',
      '添加 Google Drive 存储，按 AList 指引完成 Google OAuth。',
      '启用 WebDAV，记录地址与账号。',
      '在 CO2 填入 AList WebDAV 地址和远端目录 co2。',
    ],
    stepsEn: [
      'Install AList on an always-on device.',
      'Add Google Drive storage and complete Google OAuth following AList’s guide.',
      'Enable WebDAV and note the address and account.',
      'In CO2, enter the AList WebDAV address and remote folder co2.',
    ],
    noteZh: '国内网络访问 Google Drive 需要可用的网络环境。',
    noteEn: 'Accessing Google Drive may require a working network route.',
  ),
];

CloudProvider? cloudProviderById(String id) {
  for (final provider in cloudProviders) {
    if (provider.id == id) return provider;
  }
  return null;
}
