import { describe, it, expect } from '@ohos/hypium';
import { PlacedItem } from '../main/ets/model/Models';
import {
  angleFromPointer,
  clampToRoom,
  isInsideRoom,
  normalizeAngle,
  obbOverlap,
  pointInItem,
  resizeByHandle,
  scaledSize
} from '../main/ets/engine/Geometry';
import { findConflicts, snapValue } from '../main/ets/engine/LayoutEngine';

function item(id: string, x: number, y: number, w: number, h: number, rot: number): PlacedItem {
  return new PlacedItem(id, 'bed', x, y, w, h, rot);
}

export default function layoutEngineTest() {
  describe('Geometry 几何与碰撞', () => {
    it('正常：两个矩形明显重叠时 SAT 判定为冲突', 0, () => {
      const a = item('a', 100, 100, 100, 60, 0);
      const b = item('b', 130, 110, 100, 60, 0);
      expect(obbOverlap(a, b)).assertTrue();
      const conflicts = findConflicts([a, b]);
      expect(conflicts.length).assertEqual(1);
      expect(conflicts[0].aId).assertEqual('a');
    });

    it('边界：仅边缘接触或留有 1cm 间隙不算重叠', 0, () => {
      const a = item('a', 100, 100, 100, 60, 0);
      const touch = item('b', 200, 100, 100, 60, 0);
      expect(obbOverlap(a, touch)).assertFalse();
      const gap = item('c', 201, 100, 100, 60, 0);
      expect(obbOverlap(a, gap)).assertFalse();
      expect(findConflicts([a, touch]).length).assertEqual(0);
      expect(findConflicts([a, gap]).length).assertEqual(0);
    });

    it('边界：旋转 45° 后按真实轮廓检测，斜角相交也判为冲突', 0, () => {
      const a = item('a', 100, 100, 100, 60, 0);
      const rotated = item('b', 160, 130, 100, 60, 45);
      expect(obbOverlap(a, rotated)).assertTrue();
      const far = item('c', 240, 100, 100, 60, 45);
      expect(obbOverlap(a, far)).assertFalse();
    });

    it('边界：点命中检测考虑旋转角度', 0, () => {
      const rotated = item('r', 100, 100, 100, 20, 90);
      // 旋转 90° 后，物件在竖直方向变长
      expect(pointInItem(rotated, 100, 140)).assertTrue();
      expect(pointInItem(rotated, 140, 100)).assertFalse();
    });

    it('边界：拖动越界被拉回房间内并返回碰壁反馈', 0, () => {
      const left = clampToRoom(-50, 100, 100, 60, 0, 480, 360);
      expect(left.x).assertEqual(50);
      expect(left.hitLeft).assertTrue();
      expect(left.changed).assertTrue();

      const bottomRight = clampToRoom(999, 999, 100, 60, 0, 480, 360);
      expect(bottomRight.x).assertEqual(430);
      expect(bottomRight.y).assertEqual(330);
      expect(bottomRight.hitRight).assertTrue();
      expect(bottomRight.hitBottom).assertTrue();

      const inside = clampToRoom(240, 180, 100, 60, 0, 480, 360);
      expect(inside.changed).assertFalse();
      expect(inside.hitLeft).assertFalse();
      expect(isInsideRoom(item('ok', inside.x, inside.y, 100, 60, 0), 480, 360)).assertTrue();
    });

    it('边界：旋转 90° 后按旋转后的包围盒约束边界', 0, () => {
      // 宽100 高60 旋转90° 后水平半宽变为30
      const res = clampToRoom(-20, 5, 100, 60, 90, 480, 360);
      expect(Math.abs(res.x - 30) < 0.0001).assertTrue();
      expect(res.hitLeft).assertTrue();
      expect(Math.abs(res.y - 50) < 0.0001).assertTrue();
      expect(res.hitTop).assertTrue();
      expect(isInsideRoom(item('r', res.x, res.y, 100, 60, 90), 480, 360)).assertTrue();
    });

    it('边界：角点缩放受最小尺寸与房间最大尺寸限制', 0, () => {
      const start = item('s', 240, 180, 100, 60, 0);
      // 右下角拖到中心左上方 -> 触发最小尺寸 20
      const tiny = resizeByHandle(start, 2, 190, 150, 480, 360);
      expect(tiny.w).assertEqual(20);
      expect(tiny.h).assertEqual(20);
      // 右下角拖到很远 -> 不能超过房间尺寸
      const huge = resizeByHandle(start, 2, 9999, 9999, 480, 360);
      expect(huge.w <= 480).assertTrue();
      expect(huge.h <= 360).assertTrue();
      expect(isInsideRoom(huge, 480, 360)).assertTrue();
      // 正常放大
      const bigger = resizeByHandle(start, 2, 340, 240, 480, 360);
      expect(bigger.w).assertEqual(150);
      expect(bigger.h).assertEqual(90);
    });

    it('边界：旋转角度归一化与手柄角度吸附', 0, () => {
      expect(normalizeAngle(-30)).assertEqual(330);
      expect(normalizeAngle(720)).assertEqual(0);
      expect(normalizeAngle(359.9999)).assertEqual(0);
      expect(angleFromPointer(100, 100, 100, 50, 0)).assertEqual(0);
      expect(angleFromPointer(100, 100, 150, 100, 0)).assertEqual(90);
      expect(angleFromPointer(100, 100, 100, 150, 0)).assertEqual(180);
      // 指针约在 37° 方向，按 15° 吸附 -> 30°
      expect(angleFromPointer(100, 100, 130, 60, 15)).assertEqual(30);
    });

    it('边界：按比例缩放同时受最小尺寸约束且不超过房间', 0, () => {
      const s = item('s', 240, 180, 100, 60, 0);
      const shrink = scaledSize(s, 0.01, 480, 360);
      expect(shrink.x).assertEqual(20);
      expect(shrink.y).assertEqual(20);
      const grow = scaledSize(s, 100, 480, 360);
      expect(grow.x <= 480).assertTrue();
      expect(grow.y <= 360).assertTrue();
      const normal = scaledSize(s, 1.1, 480, 360);
      expect(Math.abs(normal.x - 110) < 0.001).assertTrue();
    });

    it('边界：网格吸附按 5cm 取整', 0, () => {
      expect(snapValue(103, 5)).assertEqual(105);
      expect(snapValue(102, 5)).assertEqual(100);
      expect(snapValue(103.4, 0)).assertEqual(103.4);
    });
  });
}