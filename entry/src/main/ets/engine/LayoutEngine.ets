import { BaseMapDef, CatalogItemDef, ConflictPair, PlacedItem } from '../model/Models';
import { obbOverlap, orientedHalfSize } from './Geometry';

/** 找出所有互相重叠的物件对（按数组顺序，i < j） */
export function findConflicts(items: PlacedItem[]): ConflictPair[] {
  const pairs: ConflictPair[] = [];
  for (let i = 0; i < items.length; i++) {
    for (let j = i + 1; j < items.length; j++) {
      if (obbOverlap(items[i], items[j])) {
        pairs.push({ aId: items[i].id, bId: items[j].id });
      }
    }
  }
  return pairs;
}

/** 收集所有参与冲突的物件 id */
export function conflictIdSet(pairs: ConflictPair[]): Set<string> {
  const set = new Set<string>();
  for (let i = 0; i < pairs.length; i++) {
    set.add(pairs[i].aId);
    set.add(pairs[i].bId);
  }
  return set;
}

/** 网格吸附：把坐标吸附到最近的 step 网格 */
export function snapValue(value: number, step: number): number {
  if (step <= 0) {
    return value;
  }
  return Math.round(value / step) * step;
}

/** 判断某物件放在 (x, y) 时是否与列表内其它物件重叠（忽略 selfId） */
export function overlapsOthers(items: PlacedItem[], selfId: string, probe: PlacedItem): boolean {
  for (let i = 0; i < items.length; i++) {
    const other = items[i];
    if (other.id === selfId) {
      continue;
    }
    if (obbOverlap(probe, other)) {
      return true;
    }
  }
  return false;
}

/**
 * 在房间内为指定尺寸的物件寻找一个不与其它物件重叠的空位。
 * 采用由内向外、步进 10cm 的网格扫描；找不到时返回 null。
 */
export function findFreeSpot(room: BaseMapDef, items: PlacedItem[], selfId: string, w: number, h: number,
  preferX: number, preferY: number, rotationDeg: number = 0): PlacedItem | null {
  const step = 10;
  const half = orientedHalfSize(w, h, rotationDeg);
  const minX = half.x;
  const maxX = room.width - half.x;
  const minY = half.y;
  const maxY = room.height - half.y;
  if (maxX < minX || maxY < minY) {
    return null;
  }
  // 生成候选点并按与偏好位置的距离排序
  const candidates: PlacedItem[] = [];
  for (let y = minY; y <= maxY + 0.01; y += step) {
    for (let x = minX; x <= maxX + 0.01; x += step) {
      candidates.push(new PlacedItem(selfId, '', x, y, w, h, rotationDeg));
    }
  }
  // 右边界/下边界可能不在网格上，补上对齐点
  candidates.push(new PlacedItem(selfId, '', minX, minY, w, h, rotationDeg));
  candidates.push(new PlacedItem(selfId, '', maxX, maxY, w, h, rotationDeg));
  candidates.sort((a: PlacedItem, b: PlacedItem): number => {
    const da = Math.pow(a.x - preferX, 2) + Math.pow(a.y - preferY, 2);
    const db = Math.pow(b.x - preferX, 2) + Math.pow(b.y - preferY, 2);
    return da - db;
  });
  for (let i = 0; i < candidates.length; i++) {
    if (!overlapsOthers(items, selfId, candidates[i])) {
      return candidates[i];
    }
  }
  return null;
}

/** 用目录数据创建一个待摆放物件（坐标为候选中心点） */
export function makePlacedItem(id: string, def: CatalogItemDef, x: number, y: number, rotation: number): PlacedItem {
  return new PlacedItem(id, def.kindId, x, y, def.w, def.h, rotation);
}