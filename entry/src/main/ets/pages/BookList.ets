import { router } from '@kit.ArkUI';
import { Book, Category } from '../model/DataModel';
import { ApiService } from '../service/ApiService';

@Entry
@Component
struct BookList {
  @State books: Book[] = [];
  @State categories: Category[] = [];
  @State keyword: string = '';
  @State publisher: string = '';
  @State author: string = '';
  @State selectedCategoryId: number = 0;
  @State selectedBookType: string = '';
  @State isLoading: boolean = false;
  @State showAdvanced: boolean = false;
  @State showAllCategories: boolean = false;
  @State searchTimer: number = -1;

  aboutToAppear(): void {
    this.loadCategories();
    this.loadBooks();
  }

  onPageShow(): void {
    this.loadBooks();
  }

  private async loadCategories(): Promise<void> {
    try {
      const result = await ApiService.getCategories();
      if (result.code === 200) {
        this.categories = result.data;
      }
    } catch (e) {
      console.error('加载分类失败');
    }
  }

  // 延迟搜索，避免频繁请求
  private debounceSearch(): void {
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    const timer = setTimeout(() => {
      this.loadBooks();
    }, 300);
    this.searchTimer = timer as number;
  }

  private async loadBooks(): Promise<void> {
    this.isLoading = true;
    try {
      const categoryId = this.selectedCategoryId > 0 ? this.selectedCategoryId : undefined;
      const kw = this.keyword || undefined;
      const pub = this.publisher || undefined;
      const aut = this.author || undefined;
      const bt = this.selectedBookType || undefined;
      const result = await ApiService.getBooks(1, 100, categoryId, kw, pub, aut, bt);
      if (result.code === 200) {
        this.books = result.data.list;
      }
    } catch (e) {
      console.error('加载图书失败');
    }
    this.isLoading = false;
  }

  private resetSearch(): void {
    this.keyword = '';
    this.publisher = '';
    this.author = '';
    this.selectedCategoryId = 0;
    this.selectedBookType = '';
    this.loadBooks();
  }

  build() {
    Column() {
      // 顶部导航栏
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(24)
          .fontColor(['#333333'])
          .onClick(() => router.back())
        Text('图书查询')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .margin({ left: 8 })
        Blank()
        Text(this.showAdvanced ? '收起筛选' : '高级筛选')
          .fontSize(14)
          .fontColor('#2196F3')
          .onClick(() => { this.showAdvanced = !this.showAdvanced; })
      }
      .width('100%')
      .height(50)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#FFFFFF')

      // 搜索栏（实时搜索）
      Row() {
        TextInput({ placeholder: '输入书名、作者、ISBN...', text: this.keyword })
          .layoutWeight(1)
          .height(40)
          .borderRadius(20)
          .backgroundColor('#F5F5F5')
          .onChange((value: string) => {
            this.keyword = value;
            this.debounceSearch();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12 })

      // 高级搜索区域
      if (this.showAdvanced) {
        Column() {
          Row() {
            Text('出版社').fontSize(13).fontColor('#666666').width(50)
            TextInput({ text: this.publisher, placeholder: '输入出版社名称' })
              .layoutWeight(1).height(36).borderRadius(8).backgroundColor('#FFFFFF')
              .onChange((value: string) => { this.publisher = value; this.debounceSearch(); })
          }.width('100%').margin({ top: 8 })

          Row() {
            Text('作者').fontSize(13).fontColor('#666666').width(50)
            TextInput({ text: this.author, placeholder: '输入作者名称' })
              .layoutWeight(1).height(36).borderRadius(8).backgroundColor('#FFFFFF')
              .onChange((value: string) => { this.author = value; this.debounceSearch(); })
          }.width('100%').margin({ top: 8 })

          Row() {
            Text('类型').fontSize(13).fontColor('#666666').width(50)
            Row() {
              this.TypeChip('全部', this.selectedBookType === '')
              this.TypeChip('普通', this.selectedBookType === 'normal')
              this.TypeChip('典藏', this.selectedBookType === 'rare')
            }.layoutWeight(1)
          }.width('100%').margin({ top: 8 })

          Row() {
            Button('重置')
              .layoutWeight(1).height(36).fontSize(14)
              .backgroundColor('#EEEEEE').fontColor('#666666')
              .onClick(() => { this.resetSearch(); })
          }.width('100%').margin({ top: 12 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8, bottom: 12 })
        .backgroundColor('#F0F0F0')
      }

      // 分类标签区域（竖向网格）
      Column() {
        Row() {
          Text('图书分类').fontSize(14).fontWeight(FontWeight.Bold).fontColor('#333333')
          Blank()
          Text(this.showAllCategories ? '收起' : '展开全部')
            .fontSize(12).fontColor('#2196F3')
            .onClick(() => { this.showAllCategories = !this.showAllCategories; })
        }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 8 })

        // 第一行：全部 + 前3个分类
        Row() {
          this.CategoryTag('全部', 0)
          if (this.categories.length > 0) { this.CategoryTag(this.categories[0].name, this.categories[0].id) }
          if (this.categories.length > 1) { this.CategoryTag(this.categories[1].name, this.categories[1].id) }
          if (this.categories.length > 2) { this.CategoryTag(this.categories[2].name, this.categories[2].id) }
        }.width('100%').padding({ left: 16, right: 16 })

        // 第二行
        Row() {
          if (this.categories.length > 3) { this.CategoryTag(this.categories[3].name, this.categories[3].id) }
          if (this.categories.length > 4) { this.CategoryTag(this.categories[4].name, this.categories[4].id) }
          if (this.categories.length > 5) { this.CategoryTag(this.categories[5].name, this.categories[5].id) }
          if (this.categories.length > 6) { this.CategoryTag(this.categories[6].name, this.categories[6].id) }
        }.width('100%').padding({ left: 16, right: 16 })

        // 展开后显示剩余分类
        if (this.showAllCategories && this.categories.length > 7) {
          Row() {
            if (this.categories.length > 7) { this.CategoryTag(this.categories[7].name, this.categories[7].id) }
          }.width('100%').padding({ left: 16, right: 16 })
        }
      }
      .width('100%')
      .backgroundColor('#FFFFFF')
      .padding({ bottom: 8 })

      // 搜索结果统计
      Row() {
        Text(`共找到 ${this.books.length} 本`)
          .fontSize(12).fontColor('#999999')
        Blank()
        if (this.selectedCategoryId > 0 || this.keyword) {
          Text('清除筛选').fontSize(12).fontColor('#FF5252')
            .onClick(() => { this.resetSearch(); })
        }
      }.width('100%').padding({ left: 16, right: 16, top: 8 })

      // 图书列表
      if (this.isLoading) {
        Column() {
          LoadingProgress().width(40).height(40)
        }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.books.length === 0) {
        Column() {
          Text('📚').fontSize(48)
          Text('暂无符合条件的图书').fontSize(16).fontColor('#999999').margin({ top: 12 })
        }.layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 12 }) {
          ForEach(this.books, (book: Book) => {
            ListItem() {
              this.BookCard(book)
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, top: 8 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }

  @Builder TypeChip(label: string, selected: boolean) {
    Text(label)
      .fontSize(12)
      .fontColor(selected ? '#FFFFFF' : '#666666')
      .backgroundColor(selected ? '#FF9800' : '#FFFFFF')
      .borderRadius(12)
      .padding({ left: 12, right: 12, top: 4, bottom: 4 })
      .margin({ right: 8 })
      .onClick(() => {
        this.selectedBookType = label === '全部' ? '' : (label === '典藏' ? 'rare' : 'normal');
        this.loadBooks();
      })
  }

  @Builder CategoryTag(name: string, id: number) {
    Text(name)
      .fontSize(13)
      .fontColor(this.selectedCategoryId === id ? '#FFFFFF' : '#666666')
      .backgroundColor(this.selectedCategoryId === id ? '#2196F3' : '#EEEEEE')
      .borderRadius(15)
      .padding({ left: 16, right: 16, top: 6, bottom: 6 })
      .margin({ right: 8, bottom: 8 })
      .layoutWeight(1)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.selectedCategoryId = id;
        this.loadBooks();
      })
  }

  @Builder BookCard(book: Book) {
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
      .backgroundColor(book.is_rare ? '#FF9800' : '#2196F3')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Column() {
        Row() {
          Text(book.title)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333333')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (book.is_rare) {
            Text('典藏')
              .fontSize(10)
              .fontColor('#FFFFFF')
              .backgroundColor('#FF9800')
              .borderRadius(4)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .margin({ left: 4 })
          }
        }.width('100%')

        Text(book.author)
          .fontSize(13)
          .fontColor('#666666')
          .margin({ top: 4 })
          .maxLines(1)
        Row() {
          Text(book.category_name || '未分类')
            .fontSize(11)
            .fontColor('#2196F3')
            .backgroundColor('#E3F2FD')
            .borderRadius(4)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          Blank()
          Text(book.available_copies > 0 ? `可借: ${book.available_copies}` : '已借完')
            .fontSize(12)
            .fontColor(book.available_copies > 0 ? '#4CAF50' : '#FF5252')
        }
        .width('100%')
        .margin({ top: 6 })

        Row() {
          Text(`⭐ ${book.rating}`)
            .fontSize(12)
            .fontColor('#FF9800')
          Blank()
          Text(book.publisher)
            .fontSize(11)
            .fontColor('#999999')
            .maxLines(1)
        }
        .width('100%')
        .margin({ top: 4 })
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
}
