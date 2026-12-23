import { promptAction } from '@kit.ArkUI';
import { BaseMapDef, Scheme } from '../model/Models';
import { BASE_MAPS, formatTime, getBaseMap } from '../data/Catalog';
import { Palette } from '../common/Theme';
import { findConflicts } from '../engine/LayoutEngine';
import { MemoryKVStore } from '../storage/KVStore';
import { WorkspaceService } from '../service/WorkspaceService';
import { SchemeThumb } from './SchemeThumb';

/** 方案列表页：继续编辑、新建方案（选择底图）、方案卡片、重命名与删除 */
@Component
export struct SchemeListPage {
  @Link schemes: Scheme[];
  svc: WorkspaceService = new WorkspaceService(new MemoryKVStore());
  onOpen: (id: string) => void = (id: string): void => {
  };
  onChanged: () => void = (): void => {
  };

  @State showCreate: boolean = false;
  @State newName: string = '';
  @State newMapId: string = 'dorm';
  @State formError: string = '';
  @State showRename: boolean = false;
  @State renameId: string = '';
  @State renameText: string = '';
  @State renameError: string = '';
  @State totalItems: number = 0;

  private toast(msg: string): void {
    promptAction.showToast({ message: msg, duration: 1600 });
  }

  private mapNameOf(id: string): string {
    return getBaseMap(id).name;
  }

  private conflictCountOf(s: Scheme): number {
    return findConflicts(s.items).length;
  }

  private openCreate(): void {
    this.newName = '';
    this.newMapId = 'dorm';
    this.formError = '';
    animateTo({ duration: 220, curve: Curve.EaseOut }, () => {
      this.showCreate = true;
    });
  }

  private closeCreate(): void {
    animateTo({ duration: 180, curve: Curve.EaseIn }, () => {
      this.showCreate = false;
    });
  }

  private confirmCreate(): void {
    try {
      const created = this.svc.createScheme(this.newName, this.newMapId);
      animateTo({ duration: 180 }, () => {
        this.showCreate = false;
      });
      this.onChanged();
      this.onOpen(created.id);
    } catch (e) {
      const err = e as Error;
      this.formError = err.message;
    }
  }

  private openRename(s: Scheme): void {
    this.renameId = s.id;
    this.renameText = s.name;
    this.renameError = '';
    animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
      this.showRename = true;
    });
  }

  private closeRename(): void {
    animateTo({ duration: 160 }, () => {
      this.showRename = false;
    });
  }

  private confirmRename(): void {
    try {
      const ok = this.svc.renameScheme(this.renameId, this.renameText);
      if (ok) {
        this.closeRename();
        this.onChanged();
        this.toast('方案已重命名');
      } else {
        this.renameError = '方案不存在，可能已被删除';
      }
    } catch (e) {
      const err = e as Error;
      this.renameError = err.message;
    }
  }

  private confirmDelete(s: Scheme): void {
    promptAction.showDialog({
      title: '删除方案',
      message: `确定删除「${s.name}」吗？删除后无法恢复。`,
      buttons: [
        { text: '取消', color: Palette.MUTED },
        { text: '删除', color: Palette.DANGER }
      ]
    }).then((res: promptAction.ShowDialogSuccessResponse) => {
      if (res.index === 1) {
        const ok = this.svc.deleteScheme(s.id);
        if (ok) {
          this.onChanged();
          this.toast('方案已删除');
        }
      }
    }).catch(() => {
      // 用户关闭弹窗
    });
  }

  @Builder
  Header() {
    Row() {
      Column() {
        Row() {
          Text('空间造物局')
            .fontSize(30)
            .fontWeight(FontWeight.Bolder)
            .fontColor(Palette.INK)
          Text('STUDIO')
            .fontSize(10)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.ACCENT)
            .letterSpacing(2)
            .margin({ left: 8, top: 10 })
        }

        Text('把房间，摆成你想要的样子')
          .fontSize(13)
          .fontColor(Palette.MUTED)
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      // 新建按钮
      Text('＋ 新建')
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor(Palette.WHITE)
        .padding({ left: 14, right: 14, top: 9, bottom: 9 })
        .borderRadius(16)
        .backgroundColor(Palette.ACCENT)
        .shadow({ radius: 10, color: 'rgba(228,87,46,0.35)', offsetY: 3 })
        .onClick(() => {
          this.openCreate();
        })
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 18, bottom: 10 })
  }

  @Builder
  HeroCard(s: Scheme) {
    Column() {
      Row() {
        Text('继续编辑')
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.MUSTARD)
          .letterSpacing(1)
        Blank()
        Text(`更新于 ${formatTime(s.updatedAt)}`)
          .fontSize(11)
          .fontColor('#B9C2CF')
      }
      .width('100%')

      Row() {
        SchemeThumb({ scheme: s, thumbWidth: 150, thumbHeight: 108 })
        Column() {
          Text(s.name)
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFDF7')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`${this.mapNameOf(s.baseMapId)} · ${s.items.length} 件物件`)
            .fontSize(12)
            .fontColor('#C9D0DA')
            .margin({ top: 6 })
          if (this.conflictCountOf(s) > 0) {
            Text(`${this.conflictCountOf(s)} 处重叠待调整`)
              .fontSize(11)
              .fontColor('#FFD0D6')
              .margin({ top: 4 })
          } else {
            Text('布局无重叠')
              .fontSize(11)
              .fontColor('#8FE0D4')
              .margin({ top: 4 })
          }
          Text('继续编辑  →')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.INK)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(12)
            .backgroundColor(Palette.MUSTARD)
            .margin({ top: 10 })
            .onClick(() => {
              this.onOpen(s.id);
            })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 12 })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .padding(14)
    .borderRadius(22)
    .backgroundColor(Palette.INK)
    .shadow({ radius: 18, color: 'rgba(31,42,55,0.28)', offsetY: 8 })
  }

  @Builder
  SchemeCard(s: Scheme) {
    Row() {
      Column() {
        SchemeThumb({ scheme: s, thumbWidth: 112, thumbHeight: 84 })
      }
      .onClick(() => {
        this.onOpen(s.id);
      })

      Column() {
        Row() {
          Text(s.name)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.INK)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (this.conflictCountOf(s) > 0) {
            Text(`重叠 ${this.conflictCountOf(s)}`)
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(Palette.DANGER)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius(6)
              .backgroundColor(Palette.DANGER_SOFT)
          }
        }
        .width('100%')

        Text(`${this.mapNameOf(s.baseMapId)} · ${s.items.length} 件物件 · ${formatTime(s.updatedAt)}`)
          .fontSize(11)
          .fontColor(Palette.MUTED)
          .margin({ top: 4 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Row() {
          Text('编辑')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.WHITE)
            .padding({ left: 11, right: 11, top: 6, bottom: 6 })
            .borderRadius(10)
            .backgroundColor(Palette.ACCENT)
            .onClick(() => {
              this.onOpen(s.id);
            })
          Text('重命名')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(Palette.INK)
            .padding({ left: 11, right: 11, top: 6, bottom: 6 })
            .borderRadius(10)
            .backgroundColor(Palette.PAPER)
            .margin({ left: 6 })
            .onClick(() => {
              this.openRename(s);
            })
          Text('删除')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(Palette.DANGER)
            .padding({ left: 11, right: 11, top: 6, bottom: 6 })
            .borderRadius(10)
            .backgroundColor(Palette.DANGER_SOFT)
            .margin({ left: 6 })
            .onClick(() => {
              this.confirmDelete(s);
            })
        }
        .margin({ top: 10 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })
    }
    .width('100%')
    .padding(10)
    .borderRadius(18)
    .backgroundColor(Palette.CARD)
    .border({ width: 1, color: Palette.LINE })
    .shadow({ radius: 12, color: 'rgba(31,42,55,0.06)', offsetY: 4 })
    .margin({ top: 12 })
  }

  @Builder
  EmptyState() {
    Column() {
      Stack() {
        Column()
          .width(132)
          .height(98)
          .borderRadius(16)
          .border({ width: 2, color: Palette.LINE, style: BorderStyle.Dashed })
          .backgroundColor(Palette.CARD)
        Text('＋')
          .fontSize(40)
          .fontColor(Palette.ACCENT)
      }

      Text('还没有方案')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(Palette.INK)
        .margin({ top: 16 })
      Text('从一块空白底图开始，\n把家具一件件摆进属于你的空间。')
        .fontSize(13)
        .fontColor(Palette.MUTED)
        .textAlign(TextAlign.Center)
        .lineHeight(20)
        .margin({ top: 8 })
      Text('＋ 新建第一份方案')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(Palette.WHITE)
        .padding({ left: 22, right: 22, top: 12, bottom: 12 })
        .borderRadius(18)
        .backgroundColor(Palette.ACCENT)
        .shadow({ radius: 12, color: 'rgba(228,87,46,0.35)', offsetY: 4 })
        .margin({ top: 20 })
        .onClick(() => {
          this.openCreate();
        })
    }
    .width('100%')
    .padding({ top: 54, bottom: 40 })
  }

  @Builder
  CreateSheet() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(20,26,34,0.45)')
        .onClick(() => {
          this.closeCreate();
        })

      Column() {
        Text('新建方案')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.INK)
        Text('先选一块底图，再给它起个名字')
          .fontSize(12)
          .fontColor(Palette.MUTED)
          .margin({ top: 4 })

        TextInput({ text: this.newName, placeholder: '例如：宿舍·开学版' })
          .maxLength(20)
          .height(46)
          .fontSize(15)
          .placeholderColor('#B5AD9E')
          .backgroundColor(Palette.PAPER)
          .borderRadius(14)
          .padding({ left: 14, right: 14 })
          .margin({ top: 14 })
          .onChange((value: string) => {
            this.newName = value;
            this.formError = '';
          })

        Text('选择空间底图')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.INK)
          .margin({ top: 16, bottom: 8 })

        Row() {
          ForEach(BASE_MAPS, (m: BaseMapDef) => {
            Column() {
              Column()
                .width(58)
                .height(Math.round(58 * m.height / m.width))
                .borderRadius(6)
                .backgroundColor(m.floorColor)
                .border({ width: 1.5, color: m.accentColor })
              Text(m.name)
                .fontSize(12)
                .fontWeight(this.newMapId === m.id ? FontWeight.Bold : FontWeight.Regular)
                .fontColor(this.newMapId === m.id ? Palette.ACCENT : Palette.INK)
                .margin({ top: 8 })
                .maxLines(1)
              Text(`${m.width / 100} × ${m.height / 100} m`)
                .fontSize(10)
                .fontColor(Palette.MUTED)
                .margin({ top: 2 })
            }
            .layoutWeight(1)
            .padding({ top: 10, bottom: 10, left: 4, right: 4 })
            .borderRadius(14)
            .backgroundColor(this.newMapId === m.id ? Palette.ACCENT_SOFT : Palette.PAPER)
            .border({ width: this.newMapId === m.id ? 1.8 : 1, color: this.newMapId === m.id ? Palette.ACCENT : Palette.LINE })
            .margin({ right: m.id === 'salon' ? 0 : 8 })
            .onClick(() => {
              this.newMapId = m.id;
              this.formError = '';
            })
          }, (m: BaseMapDef) => m.id)
        }
        .width('100%')

        Text(getBaseMap(this.newMapId).tagline)
          .fontSize(11)
          .fontColor(Palette.TEAL)
          .margin({ top: 8 })

        if (this.formError.length > 0) {
          Text(this.formError)
            .fontSize(12)
            .fontColor(Palette.DANGER)
            .margin({ top: 8 })
        }

        Row() {
          Text('取消')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Palette.INK)
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
            .height(46)
            .borderRadius(14)
            .backgroundColor(Palette.PAPER)
            .onClick(() => {
              this.closeCreate();
            })
          Text('开始布置')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.WHITE)
            .textAlign(TextAlign.Center)
            .layoutWeight(2)
            .height(46)
            .borderRadius(14)
            .backgroundColor(Palette.ACCENT)
            .margin({ left: 10 })
            .onClick(() => {
              this.confirmCreate();
            })
        }
        .width('100%')
        .margin({ top: 16 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 18, right: 18, top: 18, bottom: 22 })
      .backgroundColor(Palette.CARD)
      .borderRadius({ topLeft: 24, topRight: 24 })
    }
    .width('100%')
    .height('100%')
    .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
  }

  @Builder
  RenameSheet() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(20,26,34,0.45)')
        .onClick(() => {
          this.closeRename();
        })

      Column() {
        Text('重命名方案')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.INK)
        TextInput({ text: this.renameText, placeholder: '输入新的方案名称' })
          .maxLength(20)
          .height(46)
          .fontSize(15)
          .backgroundColor(Palette.PAPER)
          .borderRadius(14)
          .padding({ left: 14, right: 14 })
          .margin({ top: 14 })
          .onChange((value: string) => {
            this.renameText = value;
            this.renameError = '';
          })
        if (this.renameError.length > 0) {
          Text(this.renameError)
            .fontSize(12)
            .fontColor(Palette.DANGER)
            .margin({ top: 8 })
        }
        Row() {
          Text('取消')
            .fontSize(15)
            .fontColor(Palette.INK)
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
            .height(46)
            .borderRadius(14)
            .backgroundColor(Palette.PAPER)
            .onClick(() => {
              this.closeRename();
            })
          Text('保存名称')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.WHITE)
            .textAlign(TextAlign.Center)
            .layoutWeight(2)
            .height(46)
            .borderRadius(14)
            .backgroundColor(Palette.ACCENT)
            .margin({ left: 10 })
            .onClick(() => {
              this.confirmRename();
            })
        }
        .width('100%')
        .margin({ top: 16 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 18, right: 18, top: 18, bottom: 22 })
      .backgroundColor(Palette.CARD)
      .borderRadius({ topLeft: 24, topRight: 24 })
    }
    .width('100%')
    .height('100%')
    .transition(TransitionEffect.OPACITY.animation({ duration: 160 }))
  }

  build() {
    Stack() {
      Column() {
        this.Header()

        Scroll() {
          Column() {
            if (this.schemes.length > 0) {
              this.HeroCard(this.schemes[0])

              Row() {
                Text(`我的方案 · ${this.schemes.length}`)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Palette.INK)
                Blank()
                Text('最近编辑优先排序')
                  .fontSize(11)
                  .fontColor(Palette.MUTED)
              }
              .width('100%')
              .margin({ top: 22, bottom: 2 })

              ForEach(this.schemes, (s: Scheme) => {
                this.SchemeCard(s)
              }, (s: Scheme) => `${s.id}_${s.updatedAt}_${s.items.length}`)
            } else {
              this.EmptyState()
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 28 })
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')

      if (this.showCreate) {
        this.CreateSheet()
      }
      if (this.showRename) {
        this.RenameSheet()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Palette.PAPER)
  }
}