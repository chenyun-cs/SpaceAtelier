import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { KVStore } from './KVStore';

const DOMAIN = 0x0000;
const TAG = 'SpaceAtelierStore';
const PREF_NAME = 'space_atelier_prefs';

/**
 * 基于 HarmonyOS Preferences 的键值存储适配器。
 * 应用杀进程后重新打开，数据从 Preferences 文件恢复。
 */
export class PreferencesKVStore implements KVStore {
  private pref: preferences.Preferences;

  private constructor(pref: preferences.Preferences) {
    this.pref = pref;
  }

  static create(context: common.UIAbilityContext): PreferencesKVStore {
    const options: preferences.Options = { name: PREF_NAME };
    const pref = preferences.getPreferencesSync(context, options);
    return new PreferencesKVStore(pref);
  }

  getString(key: string): string {
    try {
      const value = this.pref.getSync(key, '');
      if (typeof value === 'string') {
        return value as string;
      }
      return '';
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'getSync failed: %{public}s', JSON.stringify(e));
      return '';
    }
  }

  putString(key: string, value: string): void {
    try {
      this.pref.putSync(key, value);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'putSync failed: %{public}s', JSON.stringify(e));
    }
  }

  flush(): void {
    try {
      this.pref.flush().catch((err: Error) => {
        hilog.error(DOMAIN, TAG, 'flush failed: %{public}s', err.message);
      });
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'flush exception: %{public}s', JSON.stringify(e));
    }
  }
}