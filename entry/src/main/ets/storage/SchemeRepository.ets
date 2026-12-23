import { AppState, PlacedItem, PlacedItemDTO, Scheme, SchemeDTO, StoreDTO } from '../model/Models';
import { findBaseMap } from '../data/Catalog';
import { KVStore } from './KVStore';

export const STORE_KEY = 'space_atelier_store_v1';
export const STORE_VERSION = 1;

function isFiniteNumber(v: number): boolean {
  return typeof v === 'number' && isFinite(v);
}

/**
 * 方案仓库：负责 AppState 与 JSON 字符串之间的序列化 / 反序列化与容错校验。
 */
export class SchemeRepository {
  private kv: KVStore;
  /** 上一次 load 是否发生了数据损坏并已降级恢复 */
  lastLoadHadError: boolean = false;

  constructor(kv: KVStore) {
    this.kv = kv;
  }

  /** 读取全部数据；遇到空数据、损坏 JSON、非法字段时安全降级，绝不抛出异常 */
  load(): AppState {
    this.lastLoadHadError = false;
    const state = new AppState();
    const raw = this.kv.getString(STORE_KEY);
    if (raw.length === 0) {
      return state;
    }
    try {
      const parsed = JSON.parse(raw) as StoreDTO;
      if (parsed === null || parsed === undefined || !Array.isArray(parsed.schemes)) {
        this.lastLoadHadError = true;
        return state;
      }
      const schemes: Scheme[] = [];
      const seenIds = new Set<string>();
      for (let i = 0; i < parsed.schemes.length; i++) {
        const s = parsed.schemes[i];
        const restored = this.mapScheme(s);
        if (restored !== null && !seenIds.has(restored.id)) {
          seenIds.add(restored.id);
          schemes.push(restored);
        } else {
          this.lastLoadHadError = true;
        }
      }
      state.schemes = schemes;
      const active = parsed.activeSchemeId;
      state.activeSchemeId = typeof active === 'string' && seenIds.has(active) ? active : '';
      return state;
    } catch (e) {
      this.lastLoadHadError = true;
      return state;
    }
  }

  private mapScheme(dto: SchemeDTO): Scheme | null {
    if (dto === null || dto === undefined) {
      return null;
    }
    if (typeof dto.id !== 'string' || dto.id.length === 0 || typeof dto.name !== 'string' || dto.name.length === 0) {
      return null;
    }
    if (typeof dto.baseMapId !== 'string' || findBaseMap(dto.baseMapId) === undefined) {
      return null;
    }
    if (!Array.isArray(dto.items)) {
      return null;
    }
    const items: PlacedItem[] = [];
    for (let i = 0; i < dto.items.length; i++) {
      const it = dto.items[i];
      if (it === null || it === undefined || typeof it.kindId !== 'string') {
        continue;
      }
      if (!isFiniteNumber(it.x) || !isFiniteNumber(it.y) || !isFiniteNumber(it.w) || !isFiniteNumber(it.h) ||
        !isFiniteNumber(it.rotation)) {
        continue;
      }
      // 宽高必须为正数且不超过合理范围，否则视为脏数据丢弃
      if (it.w <= 0 || it.h <= 0 || it.w > 2000 || it.h > 2000) {
        continue;
      }
      if (typeof it.id !== 'string' || it.id.length === 0) {
        continue;
      }
      items.push(new PlacedItem(it.id, it.kindId, it.x, it.y, it.w, it.h, it.rotation));
    }
    const createdAt = isFiniteNumber(dto.createdAt) ? dto.createdAt : Date.now();
    const updatedAt = isFiniteNumber(dto.updatedAt) ? dto.updatedAt : createdAt;
    return new Scheme(dto.id, dto.name, dto.baseMapId, items, createdAt, updatedAt);
  }

  /** 将状态序列化并写入 KV 存储 */
  save(state: AppState): void {
    const dto = new StoreDTOImpl();
    dto.version = STORE_VERSION;
    dto.activeSchemeId = state.activeSchemeId;
    const schemeDtos: SchemeDTO[] = [];
    for (let i = 0; i < state.schemes.length; i++) {
      schemeDtos.push(this.toDTO(state.schemes[i]));
    }
    dto.schemes = schemeDtos;
    this.kv.putString(STORE_KEY, JSON.stringify(dto));
    this.kv.flush();
  }

  private toDTO(s: Scheme): SchemeDTO {
    const items: PlacedItemDTO[] = [];
    for (let i = 0; i < s.items.length; i++) {
      const it = s.items[i];
      items.push({
        id: it.id,
        kindId: it.kindId,
        x: it.x,
        y: it.y,
        w: it.w,
        h: it.h,
        rotation: it.rotation
      });
    }
    return {
      id: s.id,
      name: s.name,
      baseMapId: s.baseMapId,
      items: items,
      createdAt: s.createdAt,
      updatedAt: s.updatedAt
    };
  }
}

class StoreDTOImpl implements StoreDTO {
  version: number = STORE_VERSION;
  activeSchemeId: string = '';
  schemes: SchemeDTO[] = [];
}