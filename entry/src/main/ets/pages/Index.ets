import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { Scheme } from '../model/Models';
import { Palette } from '../common/Theme';
import { MemoryKVStore } from '../storage/KVStore';
import { PreferencesKVStore } from '../storage/PreferencesKVStore';
import { WorkspaceService } from '../service/WorkspaceService';
import { SchemeListPage } from '../view/SchemeListPage';
import { EditorPage } from '../view/EditorPage';

/**
 * 应用入口页：负责初始化持久化存储（Preferences），并在「方案列表」与「方案编辑」之间切换。
 */
@Entry
@Component
struct Index {
  private svc: WorkspaceService = new WorkspaceService(new MemoryKVStore());
  @State ready: boolean = false;
  @State page: string = 'list';
  @State schemes: Scheme[] = [];
  @State storageFallback: boolean = false;

  aboutToAppear(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const store = PreferencesKVStore.create(ctx);
      this.svc = new WorkspaceService(store);
    } catch (e) {
      // 极少数情况下 Preferences 不可用：降级到内存存储，保证应用仍可体验
      this.storageFallback = true;
      this.svc = new WorkspaceService(new MemoryKVStore());
    }
    this.svc.load();
    this.schemes = this.svc.getSchemes();
    this.ready = true;
    if (this.storageFallback) {
      setTimeout(() => {
        promptAction.showToast({ message: '本地存储初始化失败，本次修改可能无法保存', duration: 2400 });
      }, 400);
    } else if (this.svc.wasRecovered()) {
      setTimeout(() => {
        promptAction.showToast({ message: '检测到存档数据异常，已恢复可用方案', duration: 2400 });
      }, 400);
    }
  }

  private refreshList(): void {
    this.schemes = this.svc.getSchemes();
  }

  private openEditor(id: string): void {
    const opened = this.svc.openScheme(id);
    if (opened === null) {
      promptAction.showToast({ message: '方案不存在，可能已被删除' });
      this.refreshList();
      return;
    }
    this.page = 'editor';
  }

  private exitEditor(): void {
    this.refreshList();
    this.page = 'list';
  }

  /** 物理返回键：编辑页返回时自动保存并回到列表 */
  onBackPress(): boolean {
    if (this.page === 'editor') {
      this.svc.closeCurrent();
      this.exitEditor();
      return true;
    }
    return false;
  }

  build() {
    Stack() {
      if (!this.ready) {
        Column() {
          Text('空间造物局')
            .fontSize(26)
            .fontWeight(FontWeight.Bolder)
            .fontColor(Palette.INK)
          Text('正在打开你的工作台…')
            .fontSize(12)
            .fontColor(Palette.MUTED)
            .margin({ top: 8 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Palette.PAPER)
      } else if (this.page === 'editor') {
        EditorPage({
          svc: this.svc,
          onExit: (): void => {
            this.exitEditor();
          }
        })
      } else {
        SchemeListPage({
          schemes: $schemes,
          svc: this.svc,
          onOpen: (id: string): void => {
            this.openEditor(id);
          },
          onChanged: (): void => {
            this.refreshList();
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Palette.PAPER)
  }
}