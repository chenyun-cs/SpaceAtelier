import { describe, it, expect } from '@ohos/hypium';
import { PlacedItem, Scheme } from '../main/ets/model/Models';
import { MemoryKVStore } from '../main/ets/storage/KVStore';
import { MAX_SCHEME_COUNT, WorkspaceService } from '../main/ets/service/WorkspaceService';
import { getBaseMap } from '../main/ets/data/Catalog';
import { isInsideRoom } from '../main/ets/engine/Geometry';

function expectThrow(fn: () => void): boolean {
  try {
    fn();
    return false;
  } catch (e) {
    return true;
  }
}

function newService(): WorkspaceService {
  return new WorkspaceService(new MemoryKVStore());
}

export default function workspaceServiceTest() {
  describe('WorkspaceService 方案与编辑业务', () => {
    it('正常：新建方案并添加物件，自动摆放在房间内的空位', 0, () => {
      const svc = newService();
      svc.load();
      const scheme = svc.createScheme('我的宿舍', 'dorm');
      expect(svc.getCurrent() !== null).assertTrue();
      const bed = svc.addItem('bed');
      const desk = svc.addItem('desk');
      expect(scheme.items.length).assertEqual(2);
      expect(bed.kindId).assertEqual('bed');
      // 两次添加后两件物品不应互相重叠
      expect(svc.getConflicts().length).assertEqual(0);
      const map = getBaseMap('dorm');
      expect(isInsideRoom(bed, map.width, map.height)).assertTrue();
      expect(isInsideRoom(desk, map.width, map.height)).assertTrue();
    });

    it('边界：拖动到房间外会被限制在边界内并标记 clamped', 0, () => {
      const svc = newService();
      svc.load();
      svc.createScheme('边界测试', 'dorm');
      const bed = svc.addItem('bed');
      svc.beginEdit();
      const fb = svc.liveMove(bed.id, -500, -500);
      svc.endEdit();
      expect(fb.clamped).assertTrue();
      const cur = svc.getCurrent() as Scheme;
      const moved = cur.items[0];
      // 床 200x90，中心最小为 (100, 45)
      expect(moved.x).assertEqual(100);
      expect(moved.y).assertEqual(45);
      const inside = svc.liveMove(bed.id, 150, 200);
      expect(inside.clamped).assertFalse();
    });

    it('正常：重叠可被检测，自动避让后冲突消除且可撤销', 0, () => {
      const svc = newService();
      svc.load();
      svc.createScheme('冲突测试', 'dorm');
      const bed = svc.addItem('bed');
      const desk = svc.addItem('desk');
      expect(svc.getConflicts().length).assertEqual(0);
      // 把书桌拖到与床重叠的位置
      svc.beginEdit();
      svc.liveMove(desk.id, bed.x + 20, bed.y + 10);
      svc.endEdit();
      const pairs = svc.getConflicts();
      expect(pairs.length).assertEqual(1);
      const before = svc.getCurrent() as Scheme;
      const deskPosBefore = before.items[1].x;
      // 自动避让
      const movedCount = svc.autoResolveConflicts();
      expect(movedCount > 0).assertTrue();
      expect(svc.getConflicts().length).assertEqual(0);
      // 撤销后回到冲突状态
      expect(svc.undo()).assertTrue();
      expect(svc.getConflicts().length).assertEqual(1);
      expect((svc.getCurrent() as Scheme).items[1].x).assertEqual(deskPosBefore);
    });

    it('正常：撤销与重做在添加、删除、手势移动之间保持一致', 0, () => {
      const svc = newService();
      svc.load();
      svc.createScheme('撤销测试', 'booth');
      const table = svc.addItem('table');
      svc.addItem('display');
      expect(svc.deleteItem(table.id)).assertTrue();
      expect((svc.getCurrent() as Scheme).items.length).assertEqual(1);
      // 撤销删除
      expect(svc.undo()).assertTrue();
      expect((svc.getCurrent() as Scheme).items.length).assertEqual(2);
      // 重做删除
      expect(svc.redo()).assertTrue();
      expect((svc.getCurrent() as Scheme).items.length).assertEqual(1);
      // 手势移动 -> 撤销
      const display = (svc.getCurrent() as Scheme).items[0];
      const originX = display.x;
      svc.beginEdit();
      svc.liveMove(display.id, 120, 120);
      expect(svc.endEdit()).assertTrue();
      expect((svc.getCurrent() as Scheme).items[0].x).assertEqual(120);
      expect(svc.undo()).assertTrue();
      expect((svc.getCurrent() as Scheme).items[0].x).assertEqual(originX);
    });

    it('边界：撤销/重做栈为空、手势进行中、没有打开方案时均安全返回 false', 0, () => {
      const svc = newService();
      svc.load();
      expect(svc.undo()).assertFalse();
      expect(svc.redo()).assertFalse();
      svc.createScheme('空栈', 'dorm');
      expect(svc.undo()).assertFalse();
      expect(svc.redo()).assertFalse();
      const chair = svc.addItem('chair');
      // 手势事务开始后撤销不可用
      svc.beginEdit();
      expect(svc.undo()).assertFalse();
      svc.liveMove(chair.id, chair.x + 5, chair.y);
      // 结束前不写入历史
      expect(svc.canUndo()).assertTrue();
      svc.endEdit();
      expect(svc.redo()).assertFalse();
      svc.closeCurrent();
      expect(svc.undo()).assertFalse();
    });

    it('边界：手势未产生实际变化时不会写入历史', 0, () => {
      const svc = newService();
      svc.load();
      svc.createScheme('空手势', 'dorm');
      svc.addItem('plant');
      const undoBefore = svc.canUndo();
      svc.beginEdit();
      const changed = svc.endEdit();
      expect(changed).assertFalse();
      expect(undoBefore).assertTrue();
      // 仅一次有效历史：撤销一次后回到空方案
      expect(svc.undo()).assertTrue();
      expect((svc.getCurrent() as Scheme).items.length).assertEqual(0);
      expect(svc.undo()).assertFalse();
    });

    it('边界：缩放与按钮旋转受尺寸和角度范围约束', 0, () => {
      const svc = newService();
      svc.load();
      svc.createScheme('尺寸测试', 'dorm');
      const sofa = svc.addItem('sofa');
      // 连续缩小 30 次，不应小于最小尺寸 20
      for (let i = 0; i < 30; i++) {
        svc.scaleItemBy(sofa.id, 0.5);
      }
      let cur = (svc.getCurrent() as Scheme).items[0];
      expect(cur.w >= 20).assertTrue();
      expect(cur.h >= 20).assertTrue();
      // 连续放大 30 次，不超过房间尺寸
      for (let i = 0; i < 30; i++) {
        svc.scaleItemBy(sofa.id, 1.5);
      }
      cur = (svc.getCurrent() as Scheme).items[0];
      expect(cur.w <= 480).assertTrue();
      expect(cur.h <= 360).assertTrue();
      expect(isInsideRoom(cur, 480, 360)).assertTrue();
      // 旋转归一到 [0,360)
      for (let i = 0; i < 10; i++) {
        svc.rotateItemBy(sofa.id, -45);
      }
      cur = (svc.getCurrent() as Scheme).items[0];
      expect(cur.rotation >= 0).assertTrue();
      expect(cur.rotation < 360).assertTrue();
    });

    it('边界：拖动旋转手柄可旋转物件并按 15° 吸附', 0, () => {
      const svc = newService();
      svc.load();
      svc.createScheme('旋转测试', 'booth');
      const chair = svc.addItem('chair');
      svc.beginEdit();
      // 指针在物件正右侧 -> 旋转 90°
      svc.liveRotate(chair.id, chair.x + 80, chair.y, 15);
      svc.endEdit();
      expect((svc.getCurrent() as Scheme).items[0].rotation).assertEqual(90);
    });

    it('异常：空名称、超长名称、未知底图、未知物件、不存在的方案都被正确处理', 0, () => {
      const svc = newService();
      svc.load();
      expect(expectThrow(() => {
        svc.createScheme('   ', 'dorm');
      })).assertTrue();
      expect(expectThrow(() => {
        svc.createScheme('一二三四五六七八九十一二三四五六七八九十一', 'dorm');
      })).assertTrue();
      expect(expectThrow(() => {
        svc.createScheme('未知底图', 'not_exist');
      })).assertTrue();
      expect(svc.getSchemes().length).assertEqual(0);
      expect(expectThrow(() => {
        svc.addItem('bed');
      })).assertTrue();
    });

    it('异常：未打开方案时添加物件抛错，删除/重命名/打开不存在的 id 返回安全结果', 0, () => {
      const svc = newService();
      svc.load();
      expect(expectThrow(() => {
        svc.addItem('bed');
      })).assertTrue();
      svc.createScheme('异常测试', 'dorm');
      expect(expectThrow(() => {
        svc.addItem('ufo');
      })).assertTrue();
      expect(svc.deleteItem('no-such-id')).assertFalse();
      expect(svc.rotateItemBy('no-such-id', 15)).assertFalse();
      expect(svc.scaleItemBy('no-such-id', 1.1)).assertFalse();
      expect(svc.renameScheme('no-such-id', '新名字')).assertFalse();
      expect(svc.deleteScheme('no-such-id')).assertFalse();
      expect(svc.openScheme('no-such-id')).assertNull();
      expect(svc.getConflicts().length).assertEqual(0);
    });

    it('异常：方案数量达到上限后拒绝继续新建', 0, () => {
      const svc = newService();
      svc.load();
      for (let i = 0; i < MAX_SCHEME_COUNT; i++) {
        svc.createScheme(`方案${i}`, 'dorm');
      }
      expect(svc.getSchemes().length).assertEqual(MAX_SCHEME_COUNT);
      expect(expectThrow(() => {
        svc.createScheme('超出上限', 'dorm');
      })).assertTrue();
    });

    it('异常：关闭当前方案后继续编辑不会写入旧方案', 0, () => {
      const svc = newService();
      svc.load();
      const s = svc.createScheme('多方案', 'dorm');
      svc.addItem('bed');
      svc.closeCurrent();
      expect(svc.getCurrent()).assertNull();
      expect(s.items.length).assertEqual(1);
      expect(expectThrow(() => {
        svc.addItem('sofa');
      })).assertTrue();
      expect(s.items.length).assertEqual(1);
    });
  });
}