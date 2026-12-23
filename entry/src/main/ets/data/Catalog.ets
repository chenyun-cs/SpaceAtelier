import { BaseMapDef, CatalogItemDef } from '../model/Models';

/** 空间底图库（3 种底图，覆盖宿舍 / 展位 / 活动室） */
export const BASE_MAPS: BaseMapDef[] = [
  {
    id: 'dorm',
    name: '四人间宿舍',
    tagline: '4.8m × 3.6m · 门在南墙，窗在北墙',
    width: 480,
    height: 360,
    wallTop: true,
    wallBottom: true,
    wallLeft: true,
    wallRight: true,
    door: { start: 30, length: 85, wall: 'bottom', swingX: 0, swingY: -1 },
    window: { wall: 'top', start: 170, length: 150 },
    floorColor: '#FBF4E5',
    gridColor: '#EBE1CD',
    wallColor: '#2B3440',
    accentColor: '#E4572E',
    zones: [
      { label: '睡眠区', x: 14, y: 14, w: 200, h: 170 },
      { label: '学习区', x: 270, y: 14, w: 196, h: 150 },
      { label: '进门缓冲区', x: 14, y: 240, w: 170, h: 106 }
    ]
  },
  {
    id: 'booth',
    name: '社团展位',
    tagline: '4.0m × 2.6m · 三面围合，正面开放',
    width: 400,
    height: 260,
    wallTop: true,
    wallBottom: false,
    wallLeft: true,
    wallRight: true,
    window: undefined,
    floorColor: '#EEF6F4',
    gridColor: '#DCECE8',
    wallColor: '#1F3B3A',
    accentColor: '#1B998B',
    zones: [
      { label: '展示墙', x: 12, y: 12, w: 376, h: 70 },
      { label: '接待区', x: 12, y: 165, w: 170, h: 82 },
      { label: '互动区', x: 215, y: 100, w: 173, h: 147 }
    ]
  },
  {
    id: 'salon',
    name: '小型活动室',
    tagline: '6.0m × 4.2m · 双窗采光，适合沙龙',
    width: 600,
    height: 420,
    wallTop: true,
    wallBottom: true,
    wallLeft: true,
    wallRight: true,
    door: { start: 420, length: 95, wall: 'bottom', swingX: 0, swingY: -1 },
    window: { wall: 'left', start: 110, length: 170 },
    floorColor: '#F7F1F8',
    gridColor: '#EADFF0',
    wallColor: '#2E2A3B',
    accentColor: '#7C5CBF',
    zones: [
      { label: '分享区', x: 14, y: 14, w: 240, h: 150 },
      { label: '围坐区', x: 280, y: 120, w: 306, h: 286 }
    ]
  }
];

/** 物件目录（10 种可用物件） */
export const CATALOG: CatalogItemDef[] = [
  {
    kindId: 'bed', name: '单人床', glyph: '床', w: 200, h: 90,
    fill: '#F4D9C6', stroke: '#C97B4A', category: '家具', hint: '靠墙摆放更省空间'
  },
  {
    kindId: 'desk', name: '书桌', glyph: '桌', w: 120, h: 60,
    fill: '#F7E1A0', stroke: '#C9962B', category: '家具', hint: '适合放在窗边'
  },
  {
    kindId: 'chair', name: '椅子', glyph: '椅', w: 48, h: 48,
    fill: '#BFE3E0', stroke: '#2B8A82', category: '家具', hint: '小巧灵活'
  },
  {
    kindId: 'wardrobe', name: '衣柜', glyph: '柜', w: 100, h: 60,
    fill: '#DCCBEF', stroke: '#7C5CBF', category: '家具', hint: '贴墙放置'
  },
  {
    kindId: 'shelf', name: '置物架', glyph: '架', w: 80, h: 36,
    fill: '#CFE3C8', stroke: '#5D8A4E', category: '收纳', hint: '窄长条形'
  },
  {
    kindId: 'sofa', name: '沙发', glyph: '沙', w: 180, h: 85,
    fill: '#F6C9C9', stroke: '#C05252', category: '家具', hint: '适合作为围坐中心'
  },
  {
    kindId: 'plant', name: '绿植', glyph: '绿', w: 45, h: 45,
    fill: '#CDE7B0', stroke: '#4F7A28', category: '装饰', hint: '角落里的小点缀'
  },
  {
    kindId: 'table', name: '展桌', glyph: '展', w: 120, h: 60,
    fill: '#F9D9B8', stroke: '#B8752E', category: '展陈', hint: '可拼成 L 形展台'
  },
  {
    kindId: 'display', name: '展架', glyph: '架', w: 90, h: 40,
    fill: '#BBD9F2', stroke: '#3A6EA5', category: '展陈', hint: '靠展示墙摆放'
  },
  {
    kindId: 'speaker', name: '音箱', glyph: '音', w: 42, h: 42,
    fill: '#D6DCE5', stroke: '#4A5568', category: '设备', hint: '放在角落效果更好'
  }
];

export function getBaseMap(id: string): BaseMapDef {
  for (let i = 0; i < BASE_MAPS.length; i++) {
    if (BASE_MAPS[i].id === id) {
      return BASE_MAPS[i];
    }
  }
  return BASE_MAPS[0];
}

export function findBaseMap(id: string): BaseMapDef | undefined {
  for (let i = 0; i < BASE_MAPS.length; i++) {
    if (BASE_MAPS[i].id === id) {
      return BASE_MAPS[i];
    }
  }
  return undefined;
}

export function findCatalogItem(kindId: string): CatalogItemDef | undefined {
  for (let i = 0; i < CATALOG.length; i++) {
    if (CATALOG[i].kindId === kindId) {
      return CATALOG[i];
    }
  }
  return undefined;
}

export function getCatalogItem(kindId: string): CatalogItemDef {
  const found = findCatalogItem(kindId);
  return found !== undefined ? found : CATALOG[0];
}

export function formatTime(ts: number): string {
  const d = new Date(ts);
  const pad = (n: number): string => n < 10 ? '0' + n.toString() : n.toString();
  return `${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}