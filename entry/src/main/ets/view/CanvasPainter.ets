import { BaseMapDef, CatalogItemDef, DoorDef, PlacedItem, WindowDef, ZoneHint } from '../model/Models';
import { getCatalogItem } from '../data/Catalog';
import { itemCorners, localToWorld, Vec2 } from '../engine/Geometry';
import { PaintOptions, Palette, ROTATE_HANDLE_OFFSET, ViewTransform } from '../common/Theme';

/** 根据画布尺寸与房间尺寸计算视图变换（保持比例、居中、留出边距） */
export function computeTransform(canvasW: number, canvasH: number, map: BaseMapDef, padding: number): ViewTransform {
  const availableW = Math.max(canvasW - padding * 2, 10);
  const availableH = Math.max(canvasH - padding * 2, 10);
  const scale = Math.min(availableW / map.width, availableH / map.height);
  const safeScale = scale > 0.0001 ? scale : 0.0001;
  return {
    scale: safeScale,
    offsetX: (canvasW - map.width * safeScale) / 2,
    offsetY: (canvasH - map.height * safeScale) / 2
  };
}

/** 为小预览创建默认绘制选项 */
export function thumbOptions(padding: number): PaintOptions {
  return {
    selectedId: '',
    conflictIds: new Set<string>(),
    showHandles: false,
    showGrid: false,
    showZones: false,
    padding: padding
  };
}

function roundRectPath(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, r: number): void {
  const rr = Math.max(0, Math.min(r, w / 2, h / 2));
  ctx.beginPath();
  ctx.moveTo(x + rr, y);
  ctx.lineTo(x + w - rr, y);
  ctx.arcTo(x + w, y, x + w, y + rr, rr);
  ctx.lineTo(x + w, y + h - rr);
  ctx.arcTo(x + w, y + h, x + w - rr, y + h, rr);
  ctx.lineTo(x + rr, y + h);
  ctx.arcTo(x, y + h, x, y + h - rr, rr);
  ctx.lineTo(x, y + rr);
  ctx.arcTo(x, y, x + rr, y, rr);
  ctx.closePath();
}

function sx(tf: ViewTransform, x: number): number {
  return tf.offsetX + x * tf.scale;
}

function sy(tf: ViewTransform, y: number): number {
  return tf.offsetY + y * tf.scale;
}

/** 旋转手柄在屏幕上的位置（位于物件顶部法线方向 30vp 处） */
export function rotateHandleScreenPos(item: PlacedItem, tf: ViewTransform): Vec2 {
  const top = localToWorld(item.x, item.y, item.rotation, 0, -item.h / 2);
  const up = localToWorld(item.x, item.y, item.rotation, 0, -item.h / 2 - 10);
  let dx = (up.x - top.x) * tf.scale;
  let dy = (up.y - top.y) * tf.scale;
  const len = Math.sqrt(dx * dx + dy * dy);
  if (len < 0.0001) {
    dx = 0;
    dy = -1;
  } else {
    dx = dx / len;
    dy = dy / len;
  }
  return {
    x: sx(tf, top.x) + dx * ROTATE_HANDLE_OFFSET,
    y: sy(tf, top.y) + dy * ROTATE_HANDLE_OFFSET
  };
}

function paintFloor(ctx: CanvasRenderingContext2D, map: BaseMapDef, tf: ViewTransform, showGrid: boolean,
  showZones: boolean): void {
  const rx = sx(tf, 0);
  const ry = sy(tf, 0);
  const rw = map.width * tf.scale;
  const rh = map.height * tf.scale;
  // 地面
  ctx.fillStyle = map.floorColor;
  ctx.fillRect(rx, ry, rw, rh);

  // 20cm 网格
  if (showGrid) {
    ctx.strokeStyle = map.gridColor;
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let gx = 20; gx < map.width; gx += 20) {
      ctx.moveTo(sx(tf, gx), ry);
      ctx.lineTo(sx(tf, gx), ry + rh);
    }
    for (let gy = 20; gy < map.height; gy += 20) {
      ctx.moveTo(rx, sy(tf, gy));
      ctx.lineTo(rx + rw, sy(tf, gy));
    }
    ctx.stroke();
  }

  // 功能分区提示
  if (showZones) {
    ctx.save();
    ctx.globalAlpha = 0.5;
    ctx.setLineDash([5, 4]);
    ctx.strokeStyle = map.accentColor;
    ctx.lineWidth = 1;
    for (let i = 0; i < map.zones.length; i++) {
      const z: ZoneHint = map.zones[i];
      ctx.strokeRect(sx(tf, z.x), sy(tf, z.y), z.w * tf.scale, z.h * tf.scale);
    }
    ctx.setLineDash([]);
    ctx.globalAlpha = 0.62;
    ctx.fillStyle = map.accentColor;
    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    ctx.font = 'bold 10px sans-serif';
    for (let i = 0; i < map.zones.length; i++) {
      const z: ZoneHint = map.zones[i];
      ctx.fillText(z.label, sx(tf, z.x) + 4, sy(tf, z.y) + 3);
    }
    ctx.restore();
  }
}

function wallInset(map: BaseMapDef, tf: ViewTransform): number {
  return Math.min(3, Math.max(2, map.width * tf.scale / 220));
}

function paintWalls(ctx: CanvasRenderingContext2D, map: BaseMapDef, tf: ViewTransform): void {
  const W = map.width;
  const H = map.height;
  const lw = Math.min(5.5, Math.max(3, map.width * tf.scale / 170));
  ctx.save();
  ctx.strokeStyle = map.wallColor;
  ctx.lineWidth = lw;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  const door = map.door;
  // 顶墙
  drawWallLine(ctx, tf, (door !== undefined && door.wall === 'top') ? door : undefined, 'top', W, H, map);
  // 底墙
  drawWallLine(ctx, tf, (door !== undefined && door.wall === 'bottom') ? door : undefined, 'bottom', W, H, map);
  // 左墙
  drawWallLine(ctx, tf, (door !== undefined && door.wall === 'left') ? door : undefined, 'left', W, H, map);
  // 右墙
  drawWallLine(ctx, tf, (door !== undefined && door.wall === 'right') ? door : undefined, 'right', W, H, map);

  // 窗
  const win = map.window;
  if (win !== undefined) {
    drawWindow(ctx, tf, win, W, H, map);
  }

  // 门扇与开启弧线
  if (door !== undefined) {
    drawDoor(ctx, tf, door, map);
  }
  ctx.restore();
}

function drawWallLine(ctx: CanvasRenderingContext2D, tf: ViewTransform, door: DoorDef | undefined, wall: string,
  W: number, H: number, map: BaseMapDef): void {
  const enabled = wall === 'top' ? map.wallTop : wall === 'bottom' ? map.wallBottom :
    wall === 'left' ? map.wallLeft : map.wallRight;
  if (!enabled) {
    return;
  }
  const offset = wallInset(map, tf);
  if (wall === 'top' || wall === 'bottom') {
    const y = wall === 'top' ? sy(tf, 0) + offset : sy(tf, H) - offset;
    if (door !== undefined) {
      ctx.beginPath();
      ctx.moveTo(sx(tf, 0), y);
      ctx.lineTo(sx(tf, door.start), y);
      ctx.moveTo(sx(tf, door.start + door.length), y);
      ctx.lineTo(sx(tf, W), y);
      ctx.stroke();
    } else {
      ctx.beginPath();
      ctx.moveTo(sx(tf, 0), y);
      ctx.lineTo(sx(tf, W), y);
      ctx.stroke();
    }
  } else {
    const x = wall === 'left' ? sx(tf, 0) + offset : sx(tf, W) - offset;
    if (door !== undefined) {
      ctx.beginPath();
      ctx.moveTo(x, sy(tf, 0));
      ctx.lineTo(x, sy(tf, door.start));
      ctx.moveTo(x, sy(tf, door.start + door.length));
      ctx.lineTo(x, sy(tf, H));
      ctx.stroke();
    } else {
      ctx.beginPath();
      ctx.moveTo(x, sy(tf, 0));
      ctx.lineTo(x, sy(tf, H));
      ctx.stroke();
    }
  }
}

function drawWindow(ctx: CanvasRenderingContext2D, tf: ViewTransform, win: WindowDef, W: number, H: number,
  map: BaseMapDef): void {
  const offset = wallInset(map, tf);
  ctx.save();
  ctx.lineCap = 'butt';
  if (win.wall === 'top' || win.wall === 'bottom') {
    const y = win.wall === 'top' ? sy(tf, 0) + offset : sy(tf, H) - offset;
    ctx.strokeStyle = '#9ED2EE';
    ctx.lineWidth = 6;
    ctx.beginPath();
    ctx.moveTo(sx(tf, win.start), y);
    ctx.lineTo(sx(tf, win.start + win.length), y);
    ctx.stroke();
    ctx.strokeStyle = '#FFFFFF';
    ctx.lineWidth = 1.6;
    ctx.beginPath();
    ctx.moveTo(sx(tf, win.start), y);
    ctx.lineTo(sx(tf, win.start + win.length), y);
    ctx.stroke();
  } else {
    const x = win.wall === 'left' ? sx(tf, 0) + offset : sx(tf, W) - offset;
    ctx.strokeStyle = '#9ED2EE';
    ctx.lineWidth = 6;
    ctx.beginPath();
    ctx.moveTo(x, sy(tf, win.start));
    ctx.lineTo(x, sy(tf, win.start + win.length));
    ctx.stroke();
    ctx.strokeStyle = '#FFFFFF';
    ctx.lineWidth = 1.6;
    ctx.beginPath();
    ctx.moveTo(x, sy(tf, win.start));
    ctx.lineTo(x, sy(tf, win.start + win.length));
    ctx.stroke();
  }
  ctx.restore();
}

function drawDoor(ctx: CanvasRenderingContext2D, tf: ViewTransform, door: DoorDef, map: BaseMapDef): void {
  const L = door.length * tf.scale;
  const H = map.height;
  const W = map.width;
  ctx.save();
  ctx.strokeStyle = map.accentColor;
  ctx.lineWidth = 2;
  ctx.lineCap = 'round';
  if (door.wall === 'bottom') {
    const hx = sx(tf, door.start);
    const hy = sy(tf, H) - wallInset(map, tf);
    const dirY = door.swingY >= 0 ? 1 : -1;
    // 门扇
    ctx.beginPath();
    ctx.moveTo(hx, hy);
    ctx.lineTo(hx, hy + dirY * L);
    ctx.stroke();
    // 开启弧线（虚线）
    ctx.setLineDash([3, 3]);
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    if (dirY < 0) {
      ctx.arc(hx, hy, L, -Math.PI / 2, 0, false);
    } else {
      ctx.arc(hx, hy, L, 0, Math.PI / 2, false);
    }
    ctx.stroke();
  } else if (door.wall === 'top') {
    const hx = sx(tf, door.start);
    const hy = sy(tf, 0) + wallInset(map, tf);
    const dirY = door.swingY >= 0 ? 1 : -1;
    ctx.beginPath();
    ctx.moveTo(hx, hy);
    ctx.lineTo(hx, hy + dirY * L);
    ctx.stroke();
    ctx.setLineDash([3, 3]);
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    if (dirY > 0) {
      ctx.arc(hx, hy, L, 0, Math.PI / 2, false);
    } else {
      ctx.arc(hx, hy, L, -Math.PI / 2, 0, false);
    }
    ctx.stroke();
  } else if (door.wall === 'left') {
    const hx = sx(tf, 0) + wallInset(map, tf);
    const hy = sy(tf, door.start);
    ctx.beginPath();
    ctx.moveTo(hx, hy);
    ctx.lineTo(hx + L, hy);
    ctx.stroke();
    ctx.setLineDash([3, 3]);
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    ctx.arc(hx, hy, L, 0, Math.PI / 2, false);
    ctx.stroke();
  } else {
    const hx = sx(tf, W) - wallInset(map, tf);
    const hy = sy(tf, door.start);
    ctx.beginPath();
    ctx.moveTo(hx, hy);
    ctx.lineTo(hx - L, hy);
    ctx.stroke();
    ctx.setLineDash([3, 3]);
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    ctx.arc(hx, hy, L, Math.PI / 2, Math.PI, false);
    ctx.stroke();
  }
  ctx.restore();
}

function paintItem(ctx: CanvasRenderingContext2D, item: PlacedItem, def: CatalogItemDef, tf: ViewTransform,
  selected: boolean, conflict: boolean): void {
  const w = item.w * tf.scale;
  const h = item.h * tf.scale;
  ctx.save();
  ctx.translate(sx(tf, item.x), sy(tf, item.y));
  ctx.rotate(item.rotation * Math.PI / 180);

  // 投影
  ctx.fillStyle = Palette.SHADOW;
  roundRectPath(ctx, -w / 2 + 1.2, -h / 2 + 2.4, w, h, 7);
  ctx.fill();

  // 主体
  ctx.fillStyle = def.fill;
  roundRectPath(ctx, -w / 2, -h / 2, w, h, 6);
  ctx.fill();
  ctx.strokeStyle = conflict ? Palette.DANGER : def.stroke;
  ctx.lineWidth = conflict ? 2.4 : 1.2;
  if (conflict) {
    ctx.setLineDash([5, 3]);
  }
  roundRectPath(ctx, -w / 2, -h / 2, w, h, 6);
  ctx.stroke();
  ctx.setLineDash([]);

  // 内部装饰线（类似家具平面图的双线）
  if (Math.min(w, h) > 26) {
    ctx.globalAlpha = 0.35;
    ctx.strokeStyle = def.stroke;
    ctx.lineWidth = 1;
    roundRectPath(ctx, -w / 2 + 4, -h / 2 + 4, w - 8, h - 8, 4);
    ctx.stroke();
    ctx.globalAlpha = 1;
  }

  // 文字：空间足够时同时显示图标字与名称
  const minDim = Math.min(w, h);
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  if (w >= 58 && h >= 32) {
    ctx.fillStyle = def.stroke;
    ctx.font = `bold ${Math.min(18, minDim * 0.36)}px sans-serif`;
    ctx.fillText(def.glyph, 0, -Math.min(6, minDim * 0.14));
    ctx.fillStyle = Palette.INK_SOFT;
    ctx.font = `${Math.min(10, Math.max(8, minDim * 0.2))}px sans-serif`;
    ctx.fillText(def.name, 0, Math.min(9, minDim * 0.24));
  } else if (minDim >= 13) {
    ctx.fillStyle = def.stroke;
    ctx.font = `bold ${Math.min(15, minDim * 0.48)}px sans-serif`;
    ctx.fillText(def.glyph, 0, 0);
  }

  // 选中描边
  if (selected) {
    ctx.strokeStyle = Palette.ACCENT;
    ctx.lineWidth = 2.4;
    ctx.setLineDash([]);
    roundRectPath(ctx, -w / 2 - 1.5, -h / 2 - 1.5, w + 3, h + 3, 7);
    ctx.stroke();
  }
  ctx.restore();

  // 冲突角标
  if (conflict) {
    const corners = itemCorners(item);
    let badgeX = -Number.MAX_VALUE;
    let badgeY = Number.MAX_VALUE;
    for (let i = 0; i < corners.length; i++) {
      const px = sx(tf, corners[i].x);
      const py = sy(tf, corners[i].y);
      if (px > badgeX) {
        badgeX = px;
      }
      if (py < badgeY) {
        badgeY = py;
      }
    }
    ctx.fillStyle = Palette.DANGER;
    ctx.beginPath();
    ctx.arc(badgeX, badgeY, 7, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#FFFFFF';
    ctx.font = 'bold 10px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('!', badgeX, badgeY + 0.5);
  }
}

function paintHandles(ctx: CanvasRenderingContext2D, item: PlacedItem, tf: ViewTransform): void {
  const corners = itemCorners(item);
  const topCenter = localToWorld(item.x, item.y, item.rotation, 0, -item.h / 2);
  const rot = rotateHandleScreenPos(item, tf);
  const topX = sx(tf, topCenter.x);
  const topY = sy(tf, topCenter.y);

  // 连接线
  ctx.save();
  ctx.strokeStyle = Palette.ACCENT;
  ctx.lineWidth = 1.5;
  ctx.setLineDash([3, 3]);
  ctx.beginPath();
  ctx.moveTo(topX, topY);
  ctx.lineTo(rot.x, rot.y);
  ctx.stroke();
  ctx.setLineDash([]);

  // 四角缩放手柄
  for (let i = 0; i < corners.length; i++) {
    const px = sx(tf, corners[i].x);
    const py = sy(tf, corners[i].y);
    ctx.fillStyle = '#FFFFFF';
    ctx.beginPath();
    ctx.arc(px, py, 6.5, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = Palette.ACCENT;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(px, py, 6.5, 0, Math.PI * 2);
    ctx.stroke();
  }

  // 旋转手柄
  ctx.fillStyle = Palette.ACCENT;
  ctx.beginPath();
  ctx.arc(rot.x, rot.y, 11, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = '#FFFFFF';
  ctx.font = 'bold 15px sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText('↻', rot.x, rot.y + 1);
  ctx.restore();
}

/** 绘制完整方案（底图 + 物件 + 墙 + 选中手柄），编辑器与缩略图共用 */
export function paintScheme(ctx: CanvasRenderingContext2D, canvasW: number, canvasH: number, map: BaseMapDef,
  items: PlacedItem[], tf: ViewTransform, options: PaintOptions): void {
  // 背景
  ctx.fillStyle = options.padding > 12 ? Palette.PAPER : '#FFFFFF';
  ctx.fillRect(0, 0, canvasW, canvasH);

  paintFloor(ctx, map, tf, options.showGrid, options.showZones);

  // 物件
  for (let i = 0; i < items.length; i++) {
    const item = items[i];
    const def = getCatalogItem(item.kindId);
    const conflict = options.conflictIds.has(item.id);
    const selected = options.selectedId === item.id;
    paintItem(ctx, item, def, tf, selected, conflict);
  }

  // 墙体（压在物件上方形成"围合感"）
  paintWalls(ctx, map, tf);

  // 选中手柄
  if (options.showHandles && options.selectedId.length > 0) {
    for (let i = 0; i < items.length; i++) {
      if (items[i].id === options.selectedId) {
        paintHandles(ctx, items[i], tf);
        break;
      }
    }
  }
}