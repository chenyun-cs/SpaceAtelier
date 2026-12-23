import { describe, it, expect } from '@ohos/hypium';
import { PlacedItemDTO, SchemeDTO, StoreDTO } from '../main/ets/model/Models';
import { MemoryKVStore } from '../main/ets/storage/KVStore';
import { STORE_KEY } from '../main/ets/storage/SchemeRepository';
import { WorkspaceService } from '../main/ets/service/WorkspaceService';

export default function persistenceTest() {
  describe('Preferences 存储与重启恢复', () => {
    it('正常：三份方案保存后模拟杀进程重启，方案与物件完整恢复', 0, () => {
      const kv = new MemoryKVStore();
      const svc1 = new WorkspaceService(kv);
      svc1.load();
      svc1.createScheme('宿舍·开学版', 'dorm');
      svc1.addItem('bed');
      svc1.addItem('desk');
      svc1.closeCurrent();
      svc1.createScheme('社团招新展位', 'booth');
      svc1.addItem('table');
      svc1.addItem('display');
      svc1.addItem('speaker');
      svc1.closeCurrent();
      svc1.createScheme('沙龙围坐', 'salon');
      svc1.addItem('sofa');
      svc1.closeCurrent();
      expect(svc1.getSchemes().length).assertEqual(3);

      // 模拟应用退出后重新启动：使用同一份底层存储创建全新服务实例
      const svc2 = new WorkspaceService(kv);
      svc2.load();
      expect(svc2.wasRecovered()).assertFalse();
      const schemes = svc2.getSchemes();
      expect(schemes.length).assertEqual(3);
      const byName: string[] = schemes.map((s): string => s.name);
      expect(byName.indexOf('宿舍·开学版') >= 0).assertTrue();
      expect(byName.indexOf('社团招新展位') >= 0).assertTrue();
      expect(byName.indexOf('沙龙围坐') >= 0).assertTrue();
      // 校验其中一份方案的物件与坐标完全一致
      const booth = schemes.find((s) => s.name === '社团招新展位');
      expect(booth !== undefined).assertTrue();
      if (booth !== undefined) {
        expect(booth.baseMapId).assertEqual('booth');
        expect(booth.items.length).assertEqual(3);
        expect(booth.items[0].kindId).assertEqual('table');
        expect(booth.items[2].kindId).assertEqual('speaker');
      }
    });

    it('正常：重新打开方案后恢复上次编辑上下文与精确坐标', 0, () => {
      const kv = new MemoryKVStore();
      const svc1 = new WorkspaceService(kv);
      svc1.load();
      const created = svc1.createScheme('继续编辑', 'dorm');
      const bed = svc1.addItem('bed');
      svc1.beginEdit();
      svc1.liveMove(bed.id, 123.5, 222.25, 0);
      svc1.endEdit();
      const beforeExitX = bed.x;
      const beforeExitY = bed.y;

      // 重启并重新打开该方案
      const svc2 = new WorkspaceService(kv);
      svc2.load();
      const opened = svc2.openScheme(created.id);
      expect(opened !== null).assertTrue();
      const cur = svc2.getCurrent();
      expect(cur !== null).assertTrue();
      if (cur !== null) {
        expect(cur.items.length).assertEqual(1);
        expect(cur.items[0].kindId).assertEqual('bed');
        expect(Math.abs(cur.items[0].x - beforeExitX) < 0.001).assertTrue();
        expect(Math.abs(cur.items[0].y - beforeExitY) < 0.001).assertTrue();
      }
      // 打开方案时记录的 activeSchemeId 在再次重启后仍可读取
      const svc3 = new WorkspaceService(kv);
      svc3.load();
      expect(svc3.getActiveSchemeId()).assertEqual(created.id);
    });

    it('正常：重命名、删除与自动避让的结果在重启后保持', 0, () => {
      const kv = new MemoryKVStore();
      const svc1 = new WorkspaceService(kv);
      svc1.load();
      const a = svc1.createScheme('方案A', 'dorm');
      const b = svc1.createScheme('方案B', 'booth');
      svc1.closeCurrent();
      expect(svc1.renameScheme(b.id, '方案B·改')).assertTrue();
      expect(svc1.deleteScheme(a.id)).assertTrue();
      // 在 B 中制造冲突并自动避让
      svc1.openScheme(b.id);
      const t1 = svc1.addItem('table');
      const t2 = svc1.addItem('table');
      svc1.beginEdit();
      svc1.liveMove(t2.id, t1.x, t1.y);
      svc1.endEdit();
      expect(svc1.getConflicts().length).assertEqual(1);
      const moved = svc1.autoResolveConflicts();
      expect(moved > 0).assertTrue();
      svc1.closeCurrent();

      const svc2 = new WorkspaceService(kv);
      svc2.load();
      const schemes = svc2.getSchemes();
      expect(schemes.length).assertEqual(1);
      expect(schemes[0].name).assertEqual('方案B·改');
      expect(schemes[0].items.length).assertEqual(2);
      // 重启后不存在重叠
      svc2.openScheme(schemes[0].id);
      expect(svc2.getConflicts().length).assertEqual(0);
    });

    it('正常：手势结束后立即落盘，updatedAt 递增', 0, () => {
      const kv = new MemoryKVStore();
      const svc1 = new WorkspaceService(kv);
      svc1.load();
      const s = svc1.createScheme('落盘', 'salon');
      const sofa = svc1.addItem('sofa');
      const t0 = s.updatedAt;
      svc1.beginEdit();
      svc1.liveMove(sofa.id, 200, 200);
      expect(svc1.endEdit()).assertTrue();
      const svc2 = new WorkspaceService(kv);
      svc2.load();
      const restored = svc2.getSchemes()[0];
      expect(restored.updatedAt > t0).assertTrue();
      expect(restored.items[0].x).assertEqual(200);
      expect(restored.items[0].y).assertEqual(200);
    });

    it('异常：存档 JSON 损坏时不崩溃，降级为空数据并标记已恢复', 0, () => {
      const kv = new MemoryKVStore();
      kv.corrupt(STORE_KEY, '{this is not valid json!!');
      const svc = new WorkspaceService(kv);
      svc.load();
      expect(svc.wasRecovered()).assertTrue();
      expect(svc.getSchemes().length).assertEqual(0);
      // 降级后仍可正常新建方案并覆盖损坏数据
      svc.createScheme('损坏后新建', 'dorm');
      const svc2 = new WorkspaceService(kv);
      svc2.load();
      expect(svc2.wasRecovered()).assertFalse();
      expect(svc2.getSchemes().length).assertEqual(1);
    });

    it('异常：部分脏数据（未知底图/缺字段/非法坐标）被过滤，合法方案保留', 0, () => {
      const kv = new MemoryKVStore();
      const goodItem: PlacedItemDTO = { id: 'i1', kindId: 'bed', x: 100, y: 100, w: 200, h: 90, rotation: 0 };
      const badItem: PlacedItemDTO = { id: 'i2', kindId: 'desk', x: 0, y: 0, w: 0, h: 0, rotation: 0 };
      const good: SchemeDTO = {
        id: 's-good', name: '合法方案', baseMapId: 'dorm', items: [goodItem, badItem],
        createdAt: 1000, updatedAt: 2000
      };
      const badMap: SchemeDTO = {
        id: 's-bad', name: '未知底图', baseMapId: 'moon_base', items: [], createdAt: 1, updatedAt: 1
      };
      const badName: SchemeDTO = {
        id: '', name: '', baseMapId: 'dorm', items: [], createdAt: 1, updatedAt: 1
      };
      const store: StoreDTO = {
        version: 1,
        activeSchemeId: 's-bad',
        schemes: [good, badMap, badName]
      };
      kv.corrupt(STORE_KEY, JSON.stringify(store));
      const svc = new WorkspaceService(kv);
      svc.load();
      expect(svc.wasRecovered()).assertTrue();
      const schemes = svc.getSchemes();
      expect(schemes.length).assertEqual(1);
      expect(schemes[0].id).assertEqual('s-good');
      // 非法坐标的物件被过滤，只保留合法物件
      expect(schemes[0].items.length).assertEqual(1);
      expect(schemes[0].items[0].id).assertEqual('i1');
      // activeSchemeId 指向已被过滤的方案时会被清空
      expect(svc.getActiveSchemeId()).assertEqual('');
    });

    it('异常：空存储首次启动得到空列表且不报错', 0, () => {
      const kv = new MemoryKVStore();
      const svc = new WorkspaceService(kv);
      svc.load();
      expect(svc.wasRecovered()).assertFalse();
      expect(svc.getSchemes().length).assertEqual(0);
      expect(svc.getCurrent()).assertNull();
      expect(svc.getLastEditedScheme()).assertNull();
    });
  });
}