// BookRecommend 独立页面
import { router } from '@kit.ArkUI';
import { Book, UserInfo } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct BookRecommend {
  build() {
    Column() {
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(24)
          .fontColor(['#333333'])
          .onClick(() => router.back())
        Text('图书推荐')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .margin({ left: 8 })
        Blank()
      }
      .width('100%')
      .height(50)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#FFFFFF')

      BookRecommendPageInner()
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }
}

@Component
struct BookRecommendPageInner {
  @State books: Book[] = [];
  @State isLoading: boolean = false;
  @State isLoggedIn: boolean = false;

  aboutToAppear(): void {
    const saved = AppStorage.get<string>('currentUser');
    if (saved) {
      this.isLoggedIn = true;
      this.loadRecommendations();
    }
  }

  private async loadRecommendations(): Promise<void> {
    const saved = AppStorage.get<string>('currentUser');
    if (!saved) return;
    const user = JSON.parse(saved) as UserInfo;
    this.isLoading = true;
    try {
      const result = await ApiService.getRecommendations(user.id);
      if (result.code === 200) {
        this.books = result.data;
      }
    } catch (e) {
      console.error('加载推荐失败');
    }
    this.isLoading = false;
  }

  build() {
    Column() {
      if (!this.isLoggedIn) {
        Column() {
          Text('请先登录查看推荐')
            .fontSize(16)
            .fontColor('#999999')
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.isLoading) {
        Column() {
          LoadingProgress().width(50).height(50)
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.books, (book: Book) => {
            ListItem() {
              Row() {
                Column() {
                  Text(book.title.substring(0, 1))
                    .fontSize(24)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#FFFFFF')
                }
                .width(70)
                .height(95)
                .borderRadius(8)
                .backgroundColor('#E91E63')
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)

                Column() {
                  Text(book.title)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#333333')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(book.author)
                    .fontSize(13)
                    .fontColor('#666666')
                    .margin({ top: 4 })
                  Row() {
                    Text(`⭐ ${book.rating}`)
                      .fontSize(12)
                      .fontColor('#FF9800')
                    Blank()
                    Text(book.available_copies > 0 ? '可借' : '已借完')
                      .fontSize(12)
                      .fontColor(book.available_copies > 0 ? '#4CAF50' : '#FF5252')
                  }
                  .width('100%')
                  .margin({ top: 6 })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 12 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(12)
              .backgroundColor('#FFFFFF')
              .shadow({ radius: 4, color: '#1A000000', offsetY: 2 })
              .onClick(() => {
                AppStorage.setOrCreate<number>('bookId', book.id);
                router.pushUrl({ url: 'pages/BookDetail' });
              })
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, top: 12 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }
}
