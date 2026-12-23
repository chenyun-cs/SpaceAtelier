/** 空间造物局视觉主题（暖色手账 + 建筑草图风格） */
export class Palette {
  static readonly PAPER: string = '#F4EFE4';
  static readonly PAPER_DEEP: string = '#EAE3D3';
  static readonly CARD: string = '#FFFDF7';
  static readonly INK: string = '#1F2A37';
  static readonly INK_SOFT: string = '#4A5568';
  static readonly MUTED: string = '#857D6E';
  static readonly LINE: string = '#E3D9C7';
  static readonly ACCENT: string = '#E4572E';
  static readonly ACCENT_DARK: string = '#C7431E';
  static readonly ACCENT_SOFT: string = '#FBE3D6';
  static readonly TEAL: string = '#1B998B';
  static readonly TEAL_SOFT: string = '#DDF1EE';
  static readonly MUSTARD: string = '#F2B441';
  static readonly DANGER: string = '#D7263D';
  static readonly DANGER_SOFT: string = '#FCE8EA';
  static readonly WHITE: string = '#FFFFFF';
  static readonly SHADOW: string = 'rgba(31, 42, 55, 0.12)';
}

/** 视图变换：cm -> 屏幕 vp */
export interface ViewTransform {
  scale: number;
  offsetX: number;
  offsetY: number;
}

/** 画布绘制选项 */
export interface PaintOptions {
  selectedId: string;
  conflictIds: Set<string>;
  showHandles: boolean;
  showGrid: boolean;
  showZones: boolean;
  padding: number;
}

/** 旋转手柄距物件顶部的屏幕距离（vp） */
export const ROTATE_HANDLE_OFFSET: number = 30;
/** 角点手柄命中半径（vp） */
export const CORNER_HIT_RADIUS: number = 18;
/** 旋转手柄命中半径（vp） */
export const ROTATE_HIT_RADIUS: number = 20;
/** 编辑画布四周留白（vp），为旋转手柄留出空间 */
export const EDITOR_PADDING: number = 40;