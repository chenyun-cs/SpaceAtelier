import { promptAction } from '@kit.ArkUI';
import { BaseMapDef, CatalogItemDef, PlacedItem, Scheme } from '../model/Models';
import { BASE_MAPS, CATALOG, formatTime, getBaseMap, getCatalogItem } from '../data/Catalog';
import {
  CORNER_HIT_RADIUS,
  EDITOR_PADDING,
  PaintOptions,
  Palette,
  ROTATE_HIT_RADIUS
} from '../common/Theme';
import { computeTransform, paintScheme, rotateHandleScreenPos } from './CanvasPainter';
import { itemCorners, pointInItem } from '../engine/Geometry';
import { conflictIdSet } from '../engine/LayoutEngine';
import { MemoryKVStore } from '../storage/KVStore';
import { EditFeedback, GRID_STEP_CM, WorkspaceService } from '../service/WorkspaceService';

const MODE_NONE: number = 0;
const MODE_MOVE: number = 1;
const MODE_RESIZE: number = 2;
const MODE_ROTATE: number = 3;

/**
 * 方案编辑页：Canvas 二维画布 + 触摸手势（移动 / 角点缩放 / 手柄旋转）+ 撤销重做 + 冲突检查。
 */
@Component
export struct EditorPage {
  svc: WorkspaceService = new WorkspaceService(new MemoryKVStore());
  onExit: () => void = () => {
  };
  @State selectedId: string = '';
  @State conflictCount: number = 0;
  @State canUndoFlag: boolean = false;
  @State canRedoFlag: boolean = false;
  @State snapOn: boolean = true;
  @State savedHint: string = '已自动保存';
  @State itemCount: number = 0;
  @State selectedName: string = '';
  @State selectedInfo: string = '';
  @State selectedGlyph: string = '';
  @State selectedFill: string = '#F4D9C6';
  @State selectedStroke: string = '#C97B4A';
  @State pulse: boolean = true;

  private scheme: Scheme | null = null;
  private map: BaseMapDef = BASE_MAPS[0];
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasW: number = 0;
  private canvasH: number = 0;
  private tfScale: number = 1;
  private tfOffsetX: number = 0;
  private tfOffsetY: number = 0;
  private canvasReady: boolean = false;
  private dragMode: number = MODE_NONE;
  private dragHandle: number = 0;
  private dragId: string = '';
  private dragStartItem: PlacedItem | null = null;
  private dragOffsetX: number = 0;
  private dragOffsetY: number = 0;
  private edgeToastShown: boolean = false;
  private pulseTimer: number = -1;

  aboutToAppear(): void {
    this.scheme = this.svc.getCurrent();
    if (this.scheme === null) {
      this.onExit();
      return;
    }
    this.map = getBaseMap(this.scheme.baseMapId);
    this.refreshAll();
    this.pulseTimer = setInterval(() => {
      this.pulse = !this.pulse;
    }, 700);
  }

  aboutToDisappear(): void {
    if (this.pulseTimer >= 0) {
      clearInterval(this.pulseTimer);
      this.pulseTimer = -1;
    }
  }

  private toast(msg: string): void {
    promptAction.showToast({ message: msg, duration: 1600 });
  }

  private formatNow(): string {
    return formatTime(Date.now()).substring(6);
  }

  private markSaved(): void {
    this.savedHint = '已自动保存 ' + this.formatNow();
  }

  private getSelected(): PlacedItem | null {
    if (this.scheme === null || this.selectedId.length === 0) {
      return null;
    }
    const found = this.svc.findItem(this.scheme, this.selectedId);
    return found === undefined ? null : found;
  }

  private refreshSelected(): void {
    const sel = this.getSelected();
    if (sel !== null) {
      const def = getCatalogItem(sel.kindId);
      this.selectedName = def.name;
      this.selectedGlyph = def.glyph;
      this.selectedFill = def.fill;
      this.selectedStroke = def.stroke;
      this.selectedInfo = `${Math.round(sel.w)} × ${Math.round(sel.h)} cm  ·  ${Math.round(sel.rotation)}°`;
    } else {
      this.selectedId = '';
      this.selectedName = '';
      this.selectedInfo = '';
    }
  }

  private refreshAll(): void {
    const items = this.scheme === null ? [] : this.scheme.items;
    this.itemCount = items.length;
    this.conflictCount = this.svc.getConflicts().length;
    this.canUndoFlag = this.svc.canUndo();
    this.canRedoFlag = this.svc.canRedo();
    this.refreshSelected();
  }

  private selectAnimated(id: string): void {
    animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.selectedId = id;
    });
  }

  private redraw(): void {
    if (!this.canvasReady || this.canvasW < 8 || this.canvasH < 8 || this.scheme === null) {
      return;
    }
    const tf = computeTransform(this.canvasW, this.canvasH, this.map, EDITOR_PADDING);
    this.tfScale = tf.scale;
    this.tfOffsetX = tf.offsetX;
    this.tfOffsetY = tf.offsetY;
    const conflicts = this.svc.getConflicts();
    const opts: PaintOptions = {
      selectedId: this.selectedId,
      conflictIds: conflictIdSet(conflicts),
      showHandles: true,
      showGrid: true,
      showZones: true,
      padding: EDITOR_PADDING
    };
    paintScheme(this.ctx, this.canvasW, this.canvasH, this.map, this.scheme.items, tf, opts);
  }

  // ---------------- 触摸手势 ----------------

  private beginDrag(id: string, mode: number, handle: number, offX: number, offY: number): void {
    const item = this.scheme === null ? undefined : this.svc.findItem(this.scheme, id);
    if (item === undefined) {
      return;
    }
    this.svc.beginEdit();
    this.dragMode = mode;
    this.dragHandle = handle;
    this.dragId = id;
    this.dragStartItem = item.clone();
    this.dragOffsetX = offX;
    this.dragOffsetY = offY;
    this.edgeToastShown = false;
  }

  private handleDown(px: number, py: number): void {
    if (this.scheme === null) {
      return;
    }
    const cx = (px - this.tfOffsetX) / this.tfScale;
    const cy = (py - this.tfOffsetY) / this.tfScale;

    // 1) 优先命中选中物件的旋转手柄 / 角点缩放手柄
    const sel = this.getSelected();
    if (sel !== null) {
      const rotPos = rotateHandleScreenPos(sel, { scale: this.tfScale, offsetX: this.tfOffsetX, offsetY: this.tfOffsetY });
      const rdx = px - rotPos.x;
      const rdy = py - rotPos.y;
      if (Math.sqrt(rdx * rdx + rdy * rdy) <= ROTATE_HIT_RADIUS) {
        this.beginDrag(sel.id, MODE_ROTATE, 0, 0, 0);
        return;
      }
      const corners = itemCorners(sel);
      for (let i = 0; i < corners.length; i++) {
        const hx = this.tfOffsetX + corners[i].x * this.tfScale;
        const hy = this.tfOffsetY + corners[i].y * this.tfScale;
        const dx = px - hx;
        const dy = py - hy;
        if (Math.sqrt(dx * dx + dy * dy) <= CORNER_HIT_RADIUS) {
          this.beginDrag(sel.id, MODE_RESIZE, i, 0, 0);
          return;
        }
      }
    }

    // 2) 命中物件（后绘制的在上层，倒序遍历）
    let hit: PlacedItem | null = null;
    for (let i = this.scheme.items.length - 1; i >= 0; i--) {
      if (pointInItem(this.scheme.items[i], cx, cy)) {
        hit = this.scheme.items[i];
        break;
      }
    }
    if (hit !== null) {
      const changed = this.selectedId !== hit.id;
      this.selectAnimated(hit.id);
      this.beginDrag(hit.id, MODE_MOVE, 0, cx - hit.x, cy - hit.y);
      this.refreshSelected();
      if (changed) {
        this.redraw();
      } else {
        this.redraw();
      }
    } else if (this.selectedId.length > 0) {
      this.selectAnimated('');
      this.redraw();
    }
  }

  private handleMove(px: number, py: number): void {
    if (this.dragMode === MODE_NONE || this.scheme === null) {
      return;
    }
    const cx = (px - this.tfOffsetX) / this.tfScale;
    const cy = (py - this.tfOffsetY) / this.tfScale;
    let fb: EditFeedback = { clamped: false };
    if (this.dragMode === MODE_MOVE) {
      fb = this.svc.liveMove(this.dragId, cx - this.dragOffsetX, cy - this.dragOffsetY,
        this.snapOn ? GRID_STEP_CM : 0);
    } else if (this.dragMode === MODE_RESIZE) {
      if (this.dragStartItem === null) {
        return;
      }
      fb = this.svc.liveResize(this.dragId, this.dragStartItem, this.dragHandle, cx, cy);
    } else if (this.dragMode === MODE_ROTATE) {
      fb = this.svc.liveRotate(this.dragId, cx, cy, this.snapOn ? 15 : 0);
    }
    if (fb.clamped && !this.edgeToastShown) {
      this.edgeToastShown = true;
      this.toast(this.dragMode === MODE_RESIZE ? '已达到尺寸限制（最小 20cm / 不超过房间）' : '已到达边界，物件不能超出房间');
    }
    const pairs = this.svc.getConflicts();
    this.conflictCount = pairs.length;
    this.canUndoFlag = this.svc.canUndo();
    this.refreshSelected();
    this.redraw();
  }

  private handleUp(): void {
    if (this.dragMode === MODE_NONE) {
      return;
    }
    const changed = this.svc.endEdit();
    this.dragMode = MODE_NONE;
    this.dragStartItem = null;
    if (changed) {
      this.markSaved();
    }
    this.refreshAll();
    this.redraw();
  }

  // ---------------- 按钮操作 ----------------

  private handleBack(): void {
    this.svc.closeCurrent();
    this.onExit();
  }

  private onAddItem(def: CatalogItemDef): void {
    try {
      const item = this.svc.addItem(def.kindId);
      this.selectAnimated(item.id);
      this.refreshAll();
      this.markSaved();
      this.redraw();
      this.toast(`已添加「${def.name}」，拖动可移动，拖角点可缩放`);
    } catch (e) {
      this.toast('添加失败：请先返回并重新打开一个方案');
    }
  }

  private onDeleteSelected(): void {
    if (this.selectedId.length === 0) {
      return;
    }
    const ok = this.svc.deleteItem(this.selectedId);
    if (ok) {
      this.selectAnimated('');
      this.refreshAll();
      this.markSaved();
      this.redraw();
      this.toast('已删除该物件，点击「撤销」可以恢复');
    }
  }

  private onScale(factor: number): void {
    const sel = this.getSelected();
    if (sel === null) {
      return;
    }
    const oldW = sel.w;
    const oldH = sel.h;
    this.svc.scaleItemBy(sel.id, factor);
    const after = this.getSelected();
    if (after !== null && Math.abs(after.w - oldW) < 0.001 && Math.abs(after.h - oldH) < 0.001) {
      this.toast(factor < 1 ? '已经是最小尺寸 20cm' : '已经达到房间允许的最大尺寸');
    } else {
      this.markSaved();
    }
    this.refreshAll();
    this.redraw();
  }

  private onRotate(delta: number): void {
    const sel = this.getSelected();
    if (sel === null) {
      return;
    }
    this.svc.rotateItemBy(sel.id, delta, this.snapOn ? 15 : 0);
    this.markSaved();
    this.refreshAll();
    this.redraw();
  }

  private onUndo(): void {
    if (this.svc.undo()) {
      this.refreshAll();
      this.markSaved();
      this.redraw();
      this.toast('已撤销上一步操作');
    } else {
      this.toast('没有可以撤销的操作');
    }
  }

  private onRedo(): void {
    if (this.svc.redo()) {
      this.refreshAll();
      this.markSaved();
      this.redraw();
      this.toast('已重做');
    } else {
      this.toast('没有可以重做的操作');
    }
  }

  private onCheckConflicts(): void {
    const count = this.svc.getConflicts().length;
    animateTo({ duration: 200 }, () => {
      this.conflictCount = count;
    });
    if (count === 0) {
      this.toast('检查完成：没有发现重叠，布局很清爽');
    } else {
      this.toast(`检查完成：发现 ${count} 处重叠，重叠物件已用红色虚线标出`);
    }
    this.redraw();
  }

  private onAutoResolve(): void {
    if (this.svc.getConflicts().length === 0) {
      this.toast('当前没有重叠，无需自动避让');
      return;
    }
    const moved = this.svc.autoResolveConflicts();
    if (moved > 0) {
      this.selectAnimated('');
      this.refreshAll();
      this.markSaved();
      this.redraw();
      this.toast(`已自动移动 ${moved} 件物件到空位，可点击「撤销」还原`);
    } else {
      this.toast('房间内没有找到足够空位，请手动调整或放大空间');
    }
  }

  private onClearAll(): void {
    if (this.scheme === null || this.scheme.items.length === 0) {
      this.toast('画布已经是空的了');
      return;
    }
    if (this.svc.clearItems()) {
      this.selectAnimated('');
      this.refreshAll();
      this.markSaved();
      this.redraw();
      this.toast('已清空画布，点击「撤销」可以恢复');
    }
  }

  private onToggleSnap(): void {
    this.snapOn = !this.snapOn;
    this.toast(this.snapOn ? '网格吸附已开启：移动吸附 5cm，旋转吸附 15°' : '网格吸附已关闭：可自由移动与旋转');
  }

  // ---------------- UI ----------------

  @Builder
  TopBar() {
    Row() {
      Stack() {
        Text('‹').fontSize(30).fontColor(Palette.INK).fontWeight(FontWeight.Medium).margin({ bottom: 4 })
      }
      .width(38)
      .height(38)
      .borderRadius(19)
      .backgroundColor(Palette.CARD)
      .border({ width: 1, color: Palette.LINE })
      .onClick(() => {
        this.handleBack();
      })

      Column() {
        Text(this.scheme !== null ? this.scheme.name : '')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.INK)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${this.map.name} · ${this.map.width} × ${this.map.height} cm`)
          .fontSize(11)
          .fontColor(Palette.MUTED)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })

      Row() {
        Text('撤销')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.canUndoFlag ? Palette.INK : Palette.MUTED)
          .opacity(this.canUndoFlag ? 1 : 0.45)
          .padding({ left: 10, right: 10, top: 7, bottom: 7 })
          .borderRadius(10)
          .backgroundColor(Palette.CARD)
          .border({ width: 1, color: Palette.LINE })
          .onClick(() => {
            this.onUndo();
          })
        Text('重做')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.canRedoFlag ? Palette.INK : Palette.MUTED)
          .opacity(this.canRedoFlag ? 1 : 0.45)
          .padding({ left: 10, right: 10, top: 7, bottom: 7 })
          .borderRadius(10)
          .backgroundColor(Palette.CARD)
          .border({ width: 1, color: Palette.LINE })
          .margin({ left: 6 })
          .onClick(() => {
            this.onRedo();
          })
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 8, bottom: 4 })
  }

  @Builder
  MetaBar() {
    Row() {
      Row() {
        Text('物件').fontSize(11).fontColor(Palette.MUTED)
        Text(` ${this.itemCount}`).fontSize(12).fontWeight(FontWeight.Bold).fontColor(Palette.INK)
      }
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(8)
      .backgroundColor(Palette.CARD)
      .border({ width: 1, color: Palette.LINE })

      Row() {
        if (this.conflictCount > 0) {
          Circle({ width: 7, height: 7 })
            .fill(Palette.DANGER)
            .opacity(this.pulse ? 1 : 0.25)
            .animation({ duration: 600, curve: Curve.EaseInOut })
          Text(` 冲突 ${this.conflictCount}`).fontSize(12).fontWeight(FontWeight.Bold).fontColor(Palette.DANGER)
        } else {
          Text('无冲突').fontSize(12).fontWeight(FontWeight.Medium).fontColor(Palette.TEAL)
        }
      }
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(8)
      .backgroundColor(this.conflictCount > 0 ? Palette.DANGER_SOFT : Palette.TEAL_SOFT)
      .margin({ left: 6 })

      Blank()

      Text(this.savedHint).fontSize(11).fontColor(Palette.MUTED)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 2, bottom: 4 })
  }

  @Builder
  ToolsBar() {
    Row() {
      Text(this.snapOn ? '吸附 · 开' : '吸附 · 关')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.snapOn ? Palette.TEAL : Palette.MUTED)
        .padding({ left: 10, right: 10, top: 7, bottom: 7 })
        .borderRadius(12)
        .backgroundColor(this.snapOn ? Palette.TEAL_SOFT : Palette.CARD)
        .border({ width: 1, color: this.snapOn ? Palette.TEAL : Palette.LINE })
        .onClick(() => {
          this.onToggleSnap();
        })

      Text('检查冲突')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(Palette.INK)
        .padding({ left: 10, right: 10, top: 7, bottom: 7 })
        .borderRadius(12)
        .backgroundColor(Palette.CARD)
        .border({ width: 1, color: Palette.LINE })
        .margin({ left: 6 })
        .onClick(() => {
          this.onCheckConflicts();
        })

      Text('自动避让')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(Palette.WHITE)
        .padding({ left: 10, right: 10, top: 7, bottom: 7 })
        .borderRadius(12)
        .backgroundColor(Palette.ACCENT)
        .margin({ left: 6 })
        .onClick(() => {
          this.onAutoResolve();
        })

      Blank()

      Text('清空')
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(Palette.MUTED)
        .padding({ left: 10, right: 10, top: 7, bottom: 7 })
        .borderRadius(12)
        .backgroundColor(Palette.CARD)
        .border({ width: 1, color: Palette.LINE })
        .onClick(() => {
          this.onClearAll();
        })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 6, bottom: 6 })
  }

  @Builder
  SelectionPanel() {
    Column() {
      Row() {
        Stack() {
          Text(this.selectedGlyph).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.selectedStroke)
        }
        .width(40)
        .height(40)
        .borderRadius(10)
        .backgroundColor(this.selectedFill)
        .border({ width: 1.2, color: this.selectedStroke })

        Column() {
          Text(this.selectedName).fontSize(15).fontWeight(FontWeight.Bold).fontColor(Palette.INK)
          Text(this.selectedInfo).fontSize(11).fontColor(Palette.MUTED).margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 10 })
        .layoutWeight(1)

        Text('完成')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.TEAL)
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(10)
          .backgroundColor(Palette.TEAL_SOFT)
          .onClick(() => {
            this.selectAnimated('');
            this.redraw();
          })
      }
      .width('100%')

      Row() {
        Text('－ 缩小')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.INK)
          .textAlign(TextAlign.Center)
          .layoutWeight(1)
          .height(36)
          .borderRadius(10)
          .backgroundColor(Palette.CARD)
          .border({ width: 1, color: Palette.LINE })
          .onClick(() => {
            this.onScale(0.9);
          })
        Text('＋ 放大')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.INK)
          .textAlign(TextAlign.Center)
          .layoutWeight(1)
          .height(36)
          .borderRadius(10)
          .backgroundColor(Palette.CARD)
          .border({ width: 1, color: Palette.LINE })
          .margin({ left: 8 })
          .onClick(() => {
            this.onScale(1.1);
          })
        Text('↺ 15°')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.INK)
          .textAlign(TextAlign.Center)
          .layoutWeight(1)
          .height(36)
          .borderRadius(10)
          .backgroundColor(Palette.CARD)
          .border({ width: 1, color: Palette.LINE })
          .margin({ left: 8 })
          .onClick(() => {
            this.onRotate(-15);
          })
        Text('↻ 15°')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.INK)
          .textAlign(TextAlign.Center)
          .layoutWeight(1)
          .height(36)
          .borderRadius(10)
          .backgroundColor(Palette.CARD)
          .border({ width: 1, color: Palette.LINE })
          .margin({ left: 8 })
          .onClick(() => {
            this.onRotate(15);
          })
        Text('删除')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.DANGER)
          .textAlign(TextAlign.Center)
          .layoutWeight(1)
          .height(36)
          .borderRadius(10)
          .backgroundColor(Palette.DANGER_SOFT)
          .border({ width: 1, color: '#F1C2C8' })
          .margin({ left: 8 })
          .onClick(() => {
            this.onDeleteSelected();
          })
      }
      .width('100%')
      .margin({ top: 12 })

      Text('直接拖动物件移动 · 拖四角圆点缩放 · 拖顶部 ↻ 旋转')
        .fontSize(11)
        .fontColor(Palette.MUTED)
        .margin({ top: 8 })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .backgroundColor(Palette.CARD)
    .borderRadius({ topLeft: 20, topRight: 20 })
    .border({ width: 1, color: Palette.LINE })
    .shadow({ radius: 16, color: 'rgba(31,42,55,0.10)', offsetY: -2 })
    .transition(TransitionEffect.OPACITY.animation({ duration: 180 })
      .combine(TransitionEffect.translate({ y: 18 })))
  }

  @Builder
  PalettePanel() {
    Column() {
      Row() {
        Text('物件库').fontSize(14).fontWeight(FontWeight.Bold).fontColor(Palette.INK)
        Text('轻点添加，自动放到最近的空位').fontSize(11).fontColor(Palette.MUTED).margin({ left: 8 })
        Blank()
        Text(`${CATALOG.length} 种`).fontSize(11).fontColor(Palette.MUTED)
      }
      .width('100%')
      .margin({ bottom: 8 })

      Scroll() {
        Row() {
          ForEach(CATALOG, (def: CatalogItemDef) => {
            Column() {
              Stack() {
                Text(def.glyph)
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(def.stroke)
              }
              .width(58)
              .height(46)
              .borderRadius(12)
              .backgroundColor(def.fill)
              .border({ width: 1.2, color: def.stroke })

              Text(def.name)
                .fontSize(11)
                .fontColor(Palette.INK)
                .margin({ top: 5 })
            }
            .margin({ right: 8 })
            .onClick(() => {
              this.onAddItem(def);
            })
          }, (def: CatalogItemDef) => def.kindId)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .align(Alignment.Start)

      Text('先在下方选物件，再回到画布拖动 / 缩放 / 旋转')
        .fontSize(11)
        .fontColor(Palette.MUTED)
        .margin({ top: 8 })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .backgroundColor(Palette.CARD)
    .borderRadius({ topLeft: 20, topRight: 20 })
    .border({ width: 1, color: Palette.LINE })
    .shadow({ radius: 16, color: 'rgba(31,42,55,0.10)', offsetY: -2 })
    .transition(TransitionEffect.OPACITY.animation({ duration: 180 })
      .combine(TransitionEffect.translate({ y: 18 })))
  }

  build() {
    Column() {
      this.TopBar()
      this.MetaBar()

      // 画布区域
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Canvas(this.ctx)
            .width('100%')
            .height('100%')
            .onReady(() => {
              this.canvasReady = true;
              this.redraw();
            })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down && event.touches.length > 0) {
                this.handleDown(event.touches[0].x, event.touches[0].y);
              } else if (event.type === TouchType.Move && event.touches.length > 0) {
                this.handleMove(event.touches[0].x, event.touches[0].y);
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                this.handleUp();
              }
            })
        }
        .width('100%')
        .height('100%')
        .onAreaChange((oldValue: Area, newValue: Area) => {
          const w = newValue.width as number;
          const h = newValue.height as number;
          if (Math.abs(w - this.canvasW) > 0.5 || Math.abs(h - this.canvasH) > 0.5) {
            this.canvasW = w;
            this.canvasH = h;
            this.redraw();
          }
        })

        // 冲突提示横幅
        if (this.conflictCount > 0) {
          Row() {
            Text('!')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(Palette.WHITE)
              .textAlign(TextAlign.Center)
              .width(20)
              .height(20)
              .borderRadius(10)
              .backgroundColor(Palette.DANGER)
            Text(`检测到 ${this.conflictCount} 处重叠，可拖动调整，或点下方「自动避让」`)
              .fontSize(12)
              .fontColor('#8E1B29')
              .margin({ left: 8 })
              .layoutWeight(1)
          }
          .width('92%')
          .padding({ left: 10, right: 10, top: 8, bottom: 8 })
          .borderRadius(12)
          .backgroundColor('#FDECEC')
          .border({ width: 1, color: '#F1B9BF' })
          .margin({ left: '4%', top: 8 })
          .hitTestBehavior(HitTestMode.None)
          .transition(TransitionEffect.OPACITY.animation({ duration: 200 })
            .combine(TransitionEffect.translate({ y: -10 })))
        }

        // 空画布引导
        if (this.itemCount === 0) {
          Column() {
            Text('空空如也').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Palette.INK_SOFT)
            Text('从下方「物件库」轻点一个物件\n开始你的空间设计').fontSize(12).fontColor(Palette.MUTED)
              .textAlign(TextAlign.Center)
              .margin({ top: 6 })
              .lineHeight(18)
          }
          .position({ x: '22%', y: '42%' })
          .width('56%')
          .hitTestBehavior(HitTestMode.None)
        }
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor(Palette.PAPER)
      .clip(true)

      this.ToolsBar()

      // 底部停靠区：选中物件时显示操作面板，否则显示物件库
      Column() {
        if (this.selectedId.length > 0) {
          this.SelectionPanel()
        } else {
          this.PalettePanel()
        }
      }
      .width('100%')
      .animation({ duration: 180, curve: Curve.EaseOut })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Palette.PAPER)
  }
}