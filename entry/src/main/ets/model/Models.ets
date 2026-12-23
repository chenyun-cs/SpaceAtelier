/**
 * 空间造物局 - 领域数据模型
 * 所有长度单位均为厘米(cm)，角度为度(deg)，物品坐标为「中心点」坐标。
 */

/** 底图上的功能分区提示 */
export interface ZoneHint {
  label: string;
  x: number;
  y: number;
  w: number;
  h: number;
}

/** 门：位于墙体上的一段开口，hinge 为合页所在端点 */
export interface DoorDef {
  /** 开口起点（沿墙方向） */
  start: number;
  /** 开口宽度 */
  length: number;
  /** 所在墙体：top / bottom / left / right */
  wall: string;
  /** 门朝室内开启的弧线方向 */
  swingX: number;
  swingY: number;
}

/** 窗：位于墙体上的一段 */
export interface WindowDef {
  wall: string;
  start: number;
  length: number;
}

/** 空间底图定义 */
export interface BaseMapDef {
  id: string;
  name: string;
  tagline: string;
  width: number;
  height: number;
  wallTop: boolean;
  wallBottom: boolean;
  wallLeft: boolean;
  wallRight: boolean;
  door?: DoorDef;
  window?: WindowDef;
  floorColor: string;
  gridColor: string;
  wallColor: string;
  accentColor: string;
  zones: ZoneHint[];
}

/** 物件目录项定义 */
export interface CatalogItemDef {
  kindId: string;
  name: string;
  glyph: string;
  w: number;
  h: number;
  fill: string;
  stroke: string;
  category: string;
  hint: string;
}

/** 画布上的一个已摆放物件 */
export class PlacedItem {
  id: string;
  kindId: string;
  /** 中心点 x */
  x: number;
  /** 中心点 y */
  y: number;
  w: number;
  h: number;
  rotation: number;

  constructor(id: string, kindId: string, x: number, y: number, w: number, h: number, rotation: number) {
    this.id = id;
    this.kindId = kindId;
    this.x = x;
    this.y = y;
    this.w = w;
    this.h = h;
    this.rotation = rotation;
  }

  clone(): PlacedItem {
    return new PlacedItem(this.id, this.kindId, this.x, this.y, this.w, this.h, this.rotation);
  }
}

/** 一份可命名的空间方案 */
export class Scheme {
  id: string;
  name: string;
  baseMapId: string;
  items: PlacedItem[];
  createdAt: number;
  updatedAt: number;

  constructor(id: string, name: string, baseMapId: string, items: PlacedItem[], createdAt: number, updatedAt: number) {
    this.id = id;
    this.name = name;
    this.baseMapId = baseMapId;
    this.items = items;
    this.createdAt = createdAt;
    this.updatedAt = updatedAt;
  }

  cloneItems(): PlacedItem[] {
    const copy: PlacedItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      copy.push(this.items[i].clone());
    }
    return copy;
  }
}

/** 应用整体状态（对应持久化根对象） */
export class AppState {
  schemes: Scheme[] = [];
  activeSchemeId: string = '';
}

export interface PlacedItemDTO {
  id: string;
  kindId: string;
  x: number;
  y: number;
  w: number;
  h: number;
  rotation: number;
}

export interface SchemeDTO {
  id: string;
  name: string;
  baseMapId: string;
  items: PlacedItemDTO[];
  createdAt: number;
  updatedAt: number;
}

export interface StoreDTO {
  version: number;
  activeSchemeId: string;
  schemes: SchemeDTO[];
}

/** 两件互相重叠的物件 */
export interface ConflictPair {
  aId: string;
  bId: string;
}

/** 边界约束后的反馈 */
export interface ClampFeedback {
  x: number;
  y: number;
  hitLeft: boolean;
  hitRight: boolean;
  hitTop: boolean;
  hitBottom: boolean;
  changed: boolean;
}

/** 方案摘要信息，用于列表展示 */
export interface SchemeSummary {
  id: string;
  name: string;
  baseMapId: string;
  baseMapName: string;
  itemCount: number;
  conflictCount: number;
  updatedAt: number;
}