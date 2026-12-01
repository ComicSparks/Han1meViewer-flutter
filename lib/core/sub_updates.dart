import 'package:signals_flutter/signals_flutter.dart';

/// 订阅导航上的新影片数量。关掉提示时为 0。
final subscriptionNewCount = signal(0);

/// 这次运行里改过订阅或取消订阅。回到订阅页时才刷新列表。
bool subscriptionListDirty = false;

void markSubscriptionListDirty() => subscriptionListDirty = true;

bool takeSubscriptionListDirty() {
  if (!subscriptionListDirty) return false;
  subscriptionListDirty = false;
  return true;
}
