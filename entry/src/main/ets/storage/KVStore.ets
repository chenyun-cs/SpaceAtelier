/**
 * 极简键值存储抽象：屏蔽 Preferences 底层差异，方便在本地单元测试中使用内存实现。
 */
export interface KVStore {
  getString(key: string): string;
  putString(key: string, value: string): void;
  flush(): void;
}

/** 内存实现：用于单元测试与降级兜底 */
export class MemoryKVStore implements KVStore {
  private map: Map<string, string> = new Map<string, string>();

  getString(key: string): string {
    const v = this.map.get(key);
    return v === undefined ? '' : v;
  }

  putString(key: string, value: string): void {
    this.map.set(key, value);
  }

  flush(): void {
    // 内存实现无需落盘
  }

  /** 测试辅助：模拟磁盘数据损坏 */
  corrupt(key: string, raw: string): void {
    this.map.set(key, raw);
  }
}