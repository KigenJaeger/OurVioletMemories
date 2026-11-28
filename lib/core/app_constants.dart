/// 全局常量。
///
/// 相恋起点固定为 2023.03.27，用于首页「相恋 X 天」实时计算。
final DateTime loveStartDate = DateTime(2023, 3, 27);

/// 旧版 SharedPreferences 迁移键。
const String legacyPrefsKey = 'records_json_v1';

/// 全局常量集合。
class AppConstants {
  const AppConstants._();

  /// 回收站保留天数。
  static const int trashRetentionDays = 30;

  /// 应用显示名。
  static const String appTitle = 'Our Violet Memories';

  /// 伪装模式的显示名。
  static const String decoyAppTitle = '毕业设计 · 学习打卡';
}

@Deprecated('Use AppConstants.trashRetentionDays')
const int trashRetentionDays = AppConstants.trashRetentionDays;

@Deprecated('Use AppConstants.appTitle')
const String appTitle = AppConstants.appTitle;

@Deprecated('Use AppConstants.decoyAppTitle')
const String decoyAppTitle = AppConstants.decoyAppTitle;
