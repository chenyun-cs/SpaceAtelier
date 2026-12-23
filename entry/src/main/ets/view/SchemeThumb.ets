import { Scheme } from '../model/Models';
import { getBaseMap } from '../data/Catalog';
import { computeTransform, paintScheme, thumbOptions } from './CanvasPainter';

/** 方案缩略预览：用与编辑器相同的绘制函数，把方案等比画进小画布 */
@Component
export struct SchemeThumb {
  @Prop scheme: Scheme = new Scheme('', '', 'dorm', [], 0, 0);
  @Prop thumbWidth: number = 132;
  @Prop thumbHeight: number = 96;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  private paint(): void {
    const w = this.thumbWidth;
    const h = this.thumbHeight;
    const map = getBaseMap(this.scheme.baseMapId);
    const tf = computeTransform(w, h, map, 6);
    paintScheme(this.ctx, w, h, map, this.scheme.items, tf, thumbOptions(6));
  }

  build() {
    Stack() {
      Canvas(this.ctx)
        .width(this.thumbWidth)
        .height(this.thumbHeight)
        .onReady(() => {
          this.paint();
        })
    }
    .width(this.thumbWidth)
    .height(this.thumbHeight)
    .borderRadius(12)
    .clip(true)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#E3D9C7' })
  }
}