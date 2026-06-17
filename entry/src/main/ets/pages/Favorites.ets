import { router } from '@kit.ArkUI';
import { FavoriteItem, UserInfo, CategoryColor } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct Favorites {
  @State favorites: FavoriteItem[] = [];
  @State isLoading: boolean = true;
  @State currentUser: UserInfo | null = null;

  aboutToAppear(): void {
    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      this.currentUser = JSON.parse(saved) as UserInfo;
      this.loadFavorites();
    }
  }

  onPageShow(): void {
    this.loadFavorites();
  }

  private async loadFavorites(): Promise<void> {
    if (!this.currentUser) return;
    this.isLoading = true;
    try {
      const result = await ApiService.getFavorites(this.currentUser.id);
      if (result.code === 200) { this.favorites = result.data; }
    } catch (e) { /* ignore */ }
    this.isLoading = false;
  }

  private async removeFav(bookId: number): Promise<void> {
    if (!this.currentUser) return;
    try {
      await ApiService.removeFavorite(bookId);
      this.loadFavorites();
    } catch (e) { /* ignore */ }
  }

  build() {
    Column() {
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(24).fontColor(['#FFFFFF'])
          .onClick(() => router.back())
        Text('我的收藏').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 8 })
        Blank()
      }.width('100%').height(50).padding({ left: 16, right: 16 })
        .linearGradient({ direction: GradientDirection.Right, colors: [['#AD1457', 0.0], ['#F06292', 1.0]] })

      if (this.isLoading) {
        Column() { LoadingProgress().width(50).height(50) }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.favorites.length === 0) {
        Column() {
          Text('❤️').fontSize(48)
          Text('还没有收藏图书').fontSize(16).fontColor('#999999').margin({ top: 12 })
          Text('去图书页面点击 ❤️ 收藏吧').fontSize(13).fontColor('#BBBBBB').margin({ top: 4 })
        }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.favorites, (book: FavoriteItem) => {
            ListItem() {
              Row() {
                Column() {
                  Text(CategoryColor.getEmoji(book.category_id)).fontSize(20)
                }.width(55).height(75).borderRadius(8)
                  .linearGradient({ direction: GradientDirection.Bottom, colors: CategoryColor.getColor(book.category_id) })
                  .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)

                Column() {
                  Text(book.title).fontSize(16).fontWeight(FontWeight.Bold).maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(book.author).fontSize(13).fontColor('#666666').margin({ top: 4 })
                  Row() {
                    Text(book.category_name || '').fontSize(11).fontColor('#AD1457')
                      .backgroundColor('#FCE4EC').borderRadius(4).padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    Blank()
                    Text(`⭐${book.rating}`).fontSize(12).fontColor('#FF9800')
                  }.width('100%').margin({ top: 6 })
                }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 12 })

                SymbolGlyph($r('sys.symbol.heart_fill')).fontSize(22).fontColor(['#AD1457'])
                  .onClick(() => this.removeFav(book.id))
              }.width('100%').padding(12).borderRadius(12).backgroundColor('#FFFFFF')
                .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
                .onClick(() => {
                  AppStorage.setOrCreate<number>('bookId', book.id);
                  router.pushUrl({ url: 'pages/BookDetail' });
                })
            }
          })
        }.width('100%').layoutWeight(1).padding({ left: 16, right: 16, top: 12 })
      }
    }.width('100%').height('100%').backgroundColor('#F5F5F5')
  }
}
