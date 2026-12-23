import { ClampFeedback, PlacedItem } from '../model/Models';

/** 画布二维点 */
export interface Vec2 {
  x: number;
  y: number;
}

/** 物件最小/最大尺寸（cm） */
export const MIN_ITEM_SIZE: number = 20;

function degToRad(deg: number): number {
  return deg * Math.PI / 180;
}

/** 将局部坐标（相对物件中心，未旋转）转换为世界坐标 */
export function localToWorld(cx: number, cy: number, rotationDeg: number, lx: number, ly: number): Vec2 {
  const rad = degToRad(rotationDeg);
  const cos = Math.cos(rad);
  const sin = Math.sin(rad);
  return { x: cx + lx * cos - ly * sin, y: cy + lx * sin + ly * cos };
}

/** 将世界坐标转换为相对物件中心的局部坐标（未旋转） */
export function worldToLocal(cx: number, cy: number, rotationDeg: number, wx: number, wy: number): Vec2 {
  const rad = degToRad(rotationDeg);
  const cos = Math.cos(rad);
  const sin = Math.sin(rad);
  const dx = wx - cx;
  const dy = wy - cy;
  return { x: dx * cos + dy * sin, y: -dx * sin + dy * cos };
}

/** 物件旋转后的四个角点：0 左上, 1 右上, 2 右下, 3 左下 */
export function itemCorners(item: PlacedItem): Vec2[] {
  const hw = item.w / 2;
  const hh = item.h / 2;
  const signs: number[][] = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
  const result: Vec2[] = [];
  for (let i = 0; i < signs.length; i++) {
    result.push(localToWorld(item.x, item.y, item.rotation, signs[i][0] * hw, signs[i][1] * hh));
  }
  return result;
}

/** 物件旋转后在 x / y 轴上的半宽、半高（AABB） */
export function orientedHalfSize(w: number, h: number, rotationDeg: number): Vec2 {
  const rad = degToRad(rotationDeg);
  const cos = Math.abs(Math.cos(rad));
  const sin = Math.abs(Math.sin(rad));
  return {
    x: (cos * w + sin * h) / 2,
    y: (sin * w + cos * h) / 2
  };
}

/** 点是否落在物件内部（考虑旋转） */
export function pointInItem(item: PlacedItem, px: number, py: number): boolean {
  const local = worldToLocal(item.x, item.y, item.rotation, px, py);
  return Math.abs(local.x) <= item.w / 2 && Math.abs(local.y) <= item.h / 2;
}

function project(points: Vec2[], axisX: number, axisY: number): number[] {
  let min = Number.MAX_VALUE;
  let max = -Number.MAX_VALUE;
  for (let i = 0; i < points.length; i++) {
    const v = points[i].x * axisX + points[i].y * axisY;
    if (v < min) {
      min = v;
    }
    if (v > max) {
      max = v;
    }
  }
  return [min, max];
}

/**
 * 两个可旋转矩形是否重叠（分离轴定理 SAT）。
 * 仅接触边/角不算重叠；需要穿透深度大于 EPS 才判定为重叠。
 */
export function obbOverlap(a: PlacedItem, b: PlacedItem): boolean {
  const EPS = 0.05;
  const pa = itemCorners(a);
  const pb = itemCorners(b);
  const radA = degToRad(a.rotation);
  const radB = degToRad(b.rotation);
  const axes: number[][] = [
    [Math.cos(radA), Math.sin(radA)],
    [-Math.sin(radA), Math.cos(radA)],
    [Math.cos(radB), Math.sin(radB)],
    [-Math.sin(radB), Math.cos(radB)]
  ];
  for (let i = 0; i < axes.length; i++) {
    const ax = axes[i][0];
    const ay = axes[i][1];
    const ra = project(pa, ax, ay);
    const rb = project(pb, ax, ay);
    if (ra[1] <= rb[0] + EPS || rb[1] <= ra[0] + EPS) {
      return false;
    }
  }
  return true;
}

/** 物件是否完全位于房间内（考虑旋转后的 AABB） */
export function isInsideRoom(item: PlacedItem, roomW: number, roomH: number): boolean {
  const half = orientedHalfSize(item.w, item.h, item.rotation);
  return item.x - half.x >= -0.01 && item.x + half.x <= roomW + 0.01 &&
    item.y - half.y >= -0.01 && item.y + half.y <= roomH + 0.01;
}

/**
 * 将物件中心点约束在房间边界内（考虑旋转），并返回碰壁反馈。
 * 若物件尺寸超过房间，则无法完全放入，中心会被固定在房间中心。
 */
export function clampToRoom(x: number, y: number, w: number, h: number, rotationDeg: number,
  roomW: number, roomH: number): ClampFeedback {
  const half = orientedHalfSize(w, h, rotationDeg);
  let nx = x;
  let ny = y;
  let hitLeft = false;
  let hitRight = false;
  let hitTop = false;
  let hitBottom = false;
  if (half.x * 2 >= roomW) {
    nx = roomW / 2;
  } else {
    if (x < half.x) {
      nx = half.x;
      hitLeft = true;
    } else if (x > roomW - half.x) {
      nx = roomW - half.x;
      hitRight = true;
    }
  }
  if (half.y * 2 >= roomH) {
    ny = roomH / 2;
  } else {
    if (y < half.y) {
      ny = half.y;
      hitTop = true;
    } else if (y > roomH - half.y) {
      ny = roomH - half.y;
      hitBottom = true;
    }
  }
  return {
    x: nx,
    y: ny,
    hitLeft: hitLeft,
    hitRight: hitRight,
    hitTop: hitTop,
    hitBottom: hitBottom,
    changed: Math.abs(nx - x) > 0.001 || Math.abs(ny - y) > 0.001
  };
}

/** 把角度归一化到 [0, 360) */
export function normalizeAngle(deg: number): number {
  let a = deg % 360;
  if (a < 0) {
    a += 360;
  }
  if (a >= 359.9995) {
    a = 0;
  }
  return a;
}

/** 以物件中心为锚点缩放，宽高同时受最小尺寸和房间尺寸限制 */
export function scaledSize(item: PlacedItem, factor: number, roomW: number, roomH: number): Vec2 {
  const maxW = Math.max(MIN_ITEM_SIZE, roomW);
  const maxH = Math.max(MIN_ITEM_SIZE, roomH);
  let nw = item.w * factor;
  let nh = item.h * factor;
  if (nw > maxW) {
    const k = maxW / nw;
    nw = maxW;
    nh = nh * k;
  }
  if (nh > maxH) {
    const k = maxH / nh;
    nh = maxH;
    nw = nw * k;
  }
  nw = Math.max(MIN_ITEM_SIZE, nw);
  nh = Math.max(MIN_ITEM_SIZE, nh);
  return { x: nw, y: nh };
}

/**
 * 拖动角点缩放：handleIndex 0 左上 / 1 右上 / 2 右下 / 3 左下，
 * 对角固定，指针位置换算到物件局部坐标系后计算新宽高与新中心。
 */
export function resizeByHandle(start: PlacedItem, handleIndex: number, worldX: number, worldY: number,
  roomW: number, roomH: number): PlacedItem {
  const signs: number[][] = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
  const idx = ((handleIndex % 4) + 4) % 4;
  const sx = signs[idx][0];
  const sy = signs[idx][1];
  const fixedLocalX = -sx * start.w / 2;
  const fixedLocalY = -sy * start.h / 2;
  const p = worldToLocal(start.x, start.y, start.rotation, worldX, worldY);
  const maxW = Math.min(Math.max(MIN_ITEM_SIZE, roomW), 400);
  const maxH = Math.min(Math.max(MIN_ITEM_SIZE, roomH), 400);
  let nw = Math.abs(p.x - fixedLocalX);
  let nh = Math.abs(p.y - fixedLocalY);
  nw = Math.min(maxW, Math.max(MIN_ITEM_SIZE, nw));
  nh = Math.min(maxH, Math.max(MIN_ITEM_SIZE, nh));
  const cornerLocalX = fixedLocalX + sx * nw;
  const cornerLocalY = fixedLocalY + sy * nh;
  const centerLocalX = (fixedLocalX + cornerLocalX) / 2;
  const centerLocalY = (fixedLocalY + cornerLocalY) / 2;
  const center = localToWorld(start.x, start.y, start.rotation, centerLocalX, centerLocalY);
  const clamped = clampToRoom(center.x, center.y, nw, nh, start.rotation, roomW, roomH);
  return new PlacedItem(start.id, start.kindId, clamped.x, clamped.y, nw, nh, start.rotation);
}

/**
 * 根据指针相对物件中心的角度计算旋转角度（拖动手柄时使用）。
 * 手柄位于物件正上方，因此指针在正上方时角度为 0。
 */
export function angleFromPointer(cx: number, cy: number, px: number, py: number, snapDeg: number): number {
  let deg = Math.atan2(py - cy, px - cx) * 180 / Math.PI + 90;
  if (snapDeg > 1) {
    deg = Math.round(deg / snapDeg) * snapDeg;
  }
  return normalizeAngle(deg);
}