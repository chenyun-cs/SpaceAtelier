import {
  AppState,
  ClampFeedback,
  ConflictPair,
  PlacedItem,
  PlacedItemDTO,
  Scheme,
  SchemeSummary
} from '../model/Models';
import { findBaseMap, findCatalogItem, getBaseMap } from '../data/Catalog';
import {
  angleFromPointer,
  clampToRoom,
  MIN_ITEM_SIZE,
  normalizeAngle,
  resizeByHandle,
  scaledSize
} from '../engine/Geometry';
import { findConflicts, findFreeSpot } from '../engine/LayoutEngine';
import { HistoryManager } from '../engine/HistoryManager';
import { KVStore } from '../storage/KVStore';
import { SchemeRepository } from '../storage/SchemeRepository';

export const MAX_SCHEME_COUNT = 20;
export const GRID_STEP_CM = 5;

/** 编辑反馈：一次手势后是否触碰边界 */
export interface EditFeedback {
  clamped: boolean;
}

/**
 * 工作区服务：承载「方案管理 + 画布编辑 + 撤销重做 + 持久化」的全部业务规则。
 * 不依赖任何 UI，可在本地单元测试中直接实例化验证。
 */
export class WorkspaceService {
  private repo: SchemeRepository;
  private state: AppState = new AppState();
  private currentId: string = '';
  private history: HistoryManager = new HistoryManager();
  private preEditJson: string = '';
  private inEdit: boolean = false;
  private seq: number = 0;

  constructor(kv: KVStore) {
    this.repo = new SchemeRepository(kv);
  }

  // ---------------- 加载与持久化 ----------------

  /** 从存储恢复全部数据（遇到损坏会安全降级） */
  load(): void {
    this.state = this.repo.load();
    this.currentId = '';
    this.history.clear();
    this.inEdit = false;
  }

  /** 上次加载是否发生过数据修复 */
  wasRecovered(): boolean {
    return this.repo.lastLoadHadError;
  }

  private saveNow(): void {
    this.state.activeSchemeId = this.currentId;
    this.repo.save(this.state);
  }

  private nextId(prefix: string): string {
    this.seq++;
    return `${prefix}${Date.now().toString(36)}${this.seq.toString(36)}`;
  }

  private touch(scheme: Scheme): void {
    const now = Date.now();
    scheme.updatedAt = now > scheme.updatedAt ? now : scheme.updatedAt + 1;
  }

  // ---------------- 方案管理 ----------------

  getSchemes(): Scheme[] {
    const list: Scheme[] = this.state.schemes.slice();
    list.sort((a: Scheme, b: Scheme): number => b.updatedAt - a.updatedAt);
    return list;
  }

  getSummaries(): SchemeSummary[] {
    const result: SchemeSummary[] = [];
    const list = this.getSchemes();
    for (let i = 0; i < list.length; i++) {
      const s = list[i];
      result.push({
        id: s.id,
        name: s.name,
        baseMapId: s.baseMapId,
        baseMapName: getBaseMap(s.baseMapId).name,
        itemCount: s.items.length,
        conflictCount: findConflicts(s.items).length,
        updatedAt: s.updatedAt
      });
    }
    return result;
  }

  getSchemeById(id: string): Scheme | null {
    for (let i = 0; i < this.state.schemes.length; i++) {
      if (this.state.schemes[i].id === id) {
        return this.state.schemes[i];
      }
    }
    return null;
  }

  getActiveSchemeId(): string {
    return this.state.activeSchemeId;
  }

  getLastEditedScheme(): Scheme | null {
    const list = this.getSchemes();
    return list.length > 0 ? list[0] : null;
  }

  /** 新建方案：名称不能为空，底图必须存在 */
  createScheme(name: string, baseMapId: string): Scheme {
    const trimmed = name.trim();
    if (trimmed.length === 0) {
      throw new Error('方案名称不能为空');
    }
    if (trimmed.length > 20) {
      throw new Error('方案名称不能超过20个字');
    }
    if (findBaseMap(baseMapId) === undefined) {
      throw new Error('未知的空间底图');
    }
    if (this.state.schemes.length >= MAX_SCHEME_COUNT) {
      throw new Error(`最多保存${MAX_SCHEME_COUNT}份方案，请先删除旧方案`);
    }
    const now = Date.now();
    const scheme = new Scheme(this.nextId('s'), trimmed, baseMapId, [], now, now);
    this.state.schemes.push(scheme);
    this.currentId = scheme.id;
    this.history.clear();
    this.inEdit = false;
    this.saveNow();
    return scheme;
  }

  /** 打开已有方案进入编辑；不存在时返回 null */
  openScheme(id: string): Scheme | null {
    const scheme = this.getSchemeById(id);
    if (scheme === null) {
      return null;
    }
    this.currentId = id;
    this.history.clear();
    this.inEdit = false;
    this.saveNow();
    return scheme;
  }

  /** 重命名方案；返回 false 表示方案不存在 */
  renameScheme(id: string, newName: string): boolean {
    const trimmed = newName.trim();
    if (trimmed.length === 0) {
      throw new Error('方案名称不能为空');
    }
    if (trimmed.length > 20) {
      throw new Error('方案名称不能超过20个字');
    }
    const scheme = this.getSchemeById(id);
    if (scheme === null) {
      return false;
    }
    scheme.name = trimmed;
    this.touch(scheme);
    this.saveNow();
    return true;
  }

  /** 删除方案；返回 false 表示方案不存在 */
  deleteScheme(id: string): boolean {
    let index = -1;
    for (let i = 0; i < this.state.schemes.length; i++) {
      if (this.state.schemes[i].id === id) {
        index = i;
        break;
      }
    }
    if (index < 0) {
      return false;
    }
    this.state.schemes.splice(index, 1);
    if (this.currentId === id) {
      this.currentId = '';
      this.history.clear();
      this.inEdit = false;
    }
    this.saveNow();
    return true;
  }

  /** 当前正在编辑的方案（未打开则为 null） */
  getCurrent(): Scheme | null {
    return this.getSchemeById(this.currentId);
  }

  /** 退出编辑：自动保存并清空当前上下文 */
  closeCurrent(): void {
    this.endEdit();
    this.saveNow();
    this.currentId = '';
    this.inEdit = false;
    this.history.clear();
  }

  // ---------------- 撤销 / 重做 ----------------

  private serializeItems(items: PlacedItem[]): string {
    return JSON.stringify(items);
  }

  private parseItems(json: string): PlacedItem[] {
    const dtos = JSON.parse(json) as PlacedItemDTO[];
    const items: PlacedItem[] = [];
    for (let i = 0; i < dtos.length; i++) {
      const d = dtos[i];
      items.push(new PlacedItem(d.id, d.kindId, d.x, d.y, d.w, d.h, d.rotation));
    }
    return items;
  }

  /** 记录修改前快照（用于按钮类操作） */
  private snapshot(scheme: Scheme): string {
    return this.serializeItems(scheme.items);
  }

  private commitHistory(scheme: Scheme, beforeJson: string): void {
    this.history.record(beforeJson);
    this.touch(scheme);
    this.saveNow();
  }

  canUndo(): boolean {
    return this.history.canUndo();
  }

  canRedo(): boolean {
    return this.history.canRedo();
  }

  undo(): boolean {
    if (this.inEdit) {
      return false;
    }
    const scheme = this.getCurrent();
    if (scheme === null) {
      return false;
    }
    const prev = this.history.undo(this.serializeItems(scheme.items));
    if (prev === null) {
      return false;
    }
    scheme.items = this.parseItems(prev);
    this.touch(scheme);
    this.saveNow();
    return true;
  }

  redo(): boolean {
    if (this.inEdit) {
      return false;
    }
    const scheme = this.getCurrent();
    if (scheme === null) {
      return false;
    }
    const next = this.history.redo(this.serializeItems(scheme.items));
    if (next === null) {
      return false;
    }
    scheme.items = this.parseItems(next);
    this.touch(scheme);
    this.saveNow();
    return true;
  }

  // ---------------- 手势事务 ----------------

  /** 手势开始：记录手势前的快照 */
  beginEdit(): void {
    const scheme = this.getCurrent();
    if (scheme === null) {
      return;
    }
    this.preEditJson = this.serializeItems(scheme.items);
    this.inEdit = true;
  }

  /** 手势结束：若发生真实变化则写入历史并落盘，返回是否产生修改 */
  endEdit(): boolean {
    if (!this.inEdit) {
      return false;
    }
    this.inEdit = false;
    const scheme = this.getCurrent();
    if (scheme === null) {
      return false;
    }
    const after = this.serializeItems(scheme.items);
    if (after === this.preEditJson) {
      return false;
    }
    this.history.record(this.preEditJson);
    this.touch(scheme);
    this.saveNow();
    return true;
  }

  // ---------------- 物件编辑（按钮类操作） ----------------

  /** 添加物件到首个可用空位；未知类型或未打开方案时抛出异常 */
  addItem(kindId: string): PlacedItem {
    const def = findCatalogItem(kindId);
    if (def === undefined) {
      throw new Error(`未知的物件类型：${kindId}`);
    }
    const scheme = this.getCurrent();
    if (scheme === null) {
      throw new Error('当前没有正在编辑的方案');
    }
    const map = getBaseMap(scheme.baseMapId);
    const before = this.snapshot(scheme);
    const newId = this.nextId('i');
    const spot = findFreeSpot(map, scheme.items, newId, def.w, def.h, map.width / 2, map.height / 2, 0);
    let item: PlacedItem;
    if (spot !== null) {
      item = new PlacedItem(newId, def.kindId, spot.x, spot.y, def.w, def.h, 0);
    } else {
      // 房间已满：仍允许添加，放在中心并提示冲突
      const fb = clampToRoom(map.width / 2, map.height / 2, def.w, def.h, 0, map.width, map.height);
      item = new PlacedItem(newId, def.kindId, fb.x, fb.y, def.w, def.h, 0);
    }
    scheme.items.push(item);
    this.commitHistory(scheme, before);
    return item;
  }

  /** 删除物件；返回 false 表示 id 不存在 */
  deleteItem(id: string): boolean {
    const scheme = this.getCurrent();
    if (scheme === null) {
      return false;
    }
    let index = -1;
    for (let i = 0; i < scheme.items.length; i++) {
      if (scheme.items[i].id === id) {
        index = i;
        break;
      }
    }
    if (index < 0) {
      return false;
    }
    const before = this.snapshot(scheme);
    scheme.items.splice(index, 1);
    this.commitHistory(scheme, before);
    return true;
  }

  /** 清空当前方案全部物件（可撤销） */
  clearItems(): boolean {
    const scheme = this.getCurrent();
    if (scheme === null || scheme.items.length === 0) {
      return false;
    }
    const before = this.snapshot(scheme);
    scheme.items = [];
    this.commitHistory(scheme, before);
    return true;
  }

  /** 旋转物件 delta 度；snapDeg > 1 时按 snapDeg 对齐角度 */
  rotateItemBy(id: string, delta: number, snapDeg: number = 0): boolean {
    const scheme = this.getCurrent();
    if (scheme === null) {
      return false;
    }
    const item = this.findItem(scheme, id);
    if (item === undefined) {
      return false;
    }
    const map = getBaseMap(scheme.baseMapId);
    const before = this.snapshot(scheme);
    let next = normalizeAngle(item.rotation + delta);
    if (snapDeg > 1) {
      next = normalizeAngle(Math.round(next / snapDeg) * snapDeg);
    }
    const fb = clampToRoom(item.x, item.y, item.w, item.h, next, map.width, map.height);
    item.rotation = next;
    item.x = fb.x;
    item.y = fb.y;
    this.commitHistory(scheme, before);
    return true;
  }

  /** 按比例缩放物件（以中心为锚点，尺寸受限） */
  scaleItemBy(id: string, factor: number): boolean {
    const scheme = this.getCurrent();
    if (scheme === null) {
      return false;
    }
    const item = this.findItem(scheme, id);
    if (item === undefined) {
      return false;
    }
    const map = getBaseMap(scheme.baseMapId);
    const before = this.snapshot(scheme);
    const size = scaledSize(item, factor, map.width, map.height);
    const fb = clampToRoom(item.x, item.y, size.x, size.y, item.rotation, map.width, map.height);
    item.w = size.x;
    item.h = size.y;
    item.x = fb.x;
    item.y = fb.y;
    this.commitHistory(scheme, before);
    return true;
  }

  // ---------------- 手势中的实时更新（不写历史） ----------------

  /** 拖动到目标中心点：自动吸附网格并约束在边界内 */
  liveMove(id: string, x: number, y: number, snapStep: number = 0): EditFeedback {
    const fb: EditFeedback = { clamped: false };
    const scheme = this.getCurrent();
    if (scheme === null) {
      return fb;
    }
    const item = this.findItem(scheme, id);
    if (item === undefined) {
      return fb;
    }
    const map = getBaseMap(scheme.baseMapId);
    let tx = x;
    let ty = y;
    if (snapStep > 0) {
      tx = Math.round(x / snapStep) * snapStep;
      ty = Math.round(y / snapStep) * snapStep;
    }
    const res = clampToRoom(tx, ty, item.w, item.h, item.rotation, map.width, map.height);
    item.x = res.x;
    item.y = res.y;
    fb.clamped = res.changed;
    return fb;
  }

  /** 拖动角点缩放（基于手势开始时的快照计算，保证缩放稳定） */
  liveResize(id: string, start: PlacedItem, handleIndex: number, worldX: number, worldY: number): EditFeedback {
    const fb: EditFeedback = { clamped: false };
    const scheme = this.getCurrent();
    if (scheme === null) {
      return fb;
    }
    const item = this.findItem(scheme, id);
    if (item === undefined) {
      return fb;
    }
    const map = getBaseMap(scheme.baseMapId);
    const res = resizeByHandle(start, handleIndex, worldX, worldY, map.width, map.height);
    item.x = res.x;
    item.y = res.y;
    item.w = res.w;
    item.h = res.h;
    item.rotation = res.rotation;
    fb.clamped = res.w <= MIN_ITEM_SIZE + 0.001 || res.h <= MIN_ITEM_SIZE + 0.001;
    return fb;
  }

  /** 拖动旋转手柄旋转（指针位于物件正上方时为 0°） */
  liveRotate(id: string, worldX: number, worldY: number, snapDeg: number = 0): EditFeedback {
    const fb: EditFeedback = { clamped: false };
    const scheme = this.getCurrent();
    if (scheme === null) {
      return fb;
    }
    const item = this.findItem(scheme, id);
    if (item === undefined) {
      return fb;
    }
    const map = getBaseMap(scheme.baseMapId);
    const angle = angleFromPointer(item.x, item.y, worldX, worldY, snapDeg);
    const res = clampToRoom(item.x, item.y, item.w, item.h, angle, map.width, map.height);
    item.rotation = angle;
    item.x = res.x;
    item.y = res.y;
    fb.clamped = res.changed;
    return fb;
  }

  // ---------------- 冲突检测与自动避让 ----------------

  findItem(scheme: Scheme, id: string): PlacedItem | undefined {
    for (let i = 0; i < scheme.items.length; i++) {
      if (scheme.items[i].id === id) {
        return scheme.items[i];
      }
    }
    return undefined;
  }

  /** 当前方案的冲突对列表 */
  getConflicts(): ConflictPair[] {
    const scheme = this.getCurrent();
    if (scheme === null) {
      return [];
    }
    return findConflicts(scheme.items);
  }

  /**
   * 自动避让：依次把冲突对中的后一件物品移动到最近的空位。
   * 返回被移动的物件数量；全部移动成功后为一次可撤销的修改。
   */
  autoResolveConflicts(): number {
    const scheme = this.getCurrent();
    if (scheme === null) {
      return 0;
    }
    const before = this.snapshot(scheme);
    const map = getBaseMap(scheme.baseMapId);
    let moved = 0;
    let guard = 0;
    while (guard < 60) {
      const pairs = findConflicts(scheme.items);
      if (pairs.length === 0) {
        break;
      }
      guard++;
      const pair = pairs[0];
      const moving = this.findItem(scheme, pair.bId);
      if (moving === undefined) {
        break;
      }
      const spot = findFreeSpot(map, scheme.items, moving.id, moving.w, moving.h, moving.x, moving.y, moving.rotation);
      if (spot === null) {
        break;
      }
      moving.x = spot.x;
      moving.y = spot.y;
      moved++;
    }
    if (moved > 0) {
      this.commitHistory(scheme, before);
    }
    return moved;
  }
}